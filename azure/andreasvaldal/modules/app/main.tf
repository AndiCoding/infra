# One app environment (staging or prod). Safe to destroy and rebuild:
# all data, secrets and flags live in the persistent stack.

locals {
  suffix = "${var.name}-${var.environment}"
  tags = {
    project     = var.name
    managed_by  = "terraform"
    stack       = "app"
    environment = var.environment
  }
}

# --- Look up the persistent stack by name (no shared state between stacks) ---

data "azurerm_resource_group" "persistent" {
  name = "rg-${var.name}-persistent"
}

data "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.name}"
  resource_group_name = data.azurerm_resource_group.persistent.name
}

data "azurerm_key_vault" "main" {
  name                = "kv-${var.name}"
  resource_group_name = data.azurerm_resource_group.persistent.name
}

data "azurerm_app_configuration" "main" {
  name                = "appcs-${var.name}"
  resource_group_name = data.azurerm_resource_group.persistent.name
}

data "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.name}"
  resource_group_name = data.azurerm_resource_group.persistent.name
}

data "azurerm_monitor_action_group" "alerts" {
  name                = "ag-${var.name}-alerts"
  resource_group_name = data.azurerm_resource_group.persistent.name
}

resource "azurerm_resource_group" "app" {
  name     = "rg-${local.suffix}"
  location = var.location
  tags     = local.tags
}

# --- Frontend: Static Web Apps (free, global edge, preview environment per PR) ---

resource "azurerm_static_web_app" "site" {
  name                         = "swa-${local.suffix}"
  resource_group_name          = azurerm_resource_group.app.name
  location                     = var.static_web_app_location
  sku_tier                     = "Free"
  sku_size                     = "Free"
  preview_environments_enabled = var.environment == "staging" # review apps hang off staging
  tags                         = local.tags
}

# --- Backend: FastAPI on Container Apps, with a managed identity instead of keys ---

resource "azurerm_user_assigned_identity" "api" {
  name                = "id-${local.suffix}-api"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location
  tags                = local.tags
}

# Linked to the capped Log Analytics workspace (0.1 GB/day stays inside the 5 GB/month free grant).
resource "azurerm_container_app_environment" "main" {
  name                       = "cae-${local.suffix}"
  resource_group_name        = azurerm_resource_group.app.name
  location                   = azurerm_resource_group.app.location
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  tags                       = local.tags

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
}

resource "azurerm_container_app" "api" {
  name                         = "ca-${local.suffix}-api"
  resource_group_name          = azurerm_resource_group.app.name
  container_app_environment_id = azurerm_container_app_environment.main.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.api.id]
  }

  template {
    min_replicas = 0 # scale to zero: no traffic, no cost
    max_replicas = 1

    container {
      name   = "api"
      image  = var.api_image
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "APP_ENVIRONMENT"
        value = var.environment
      }
      env {
        name  = "APP_CORS_ORIGINS"
        value = join(",", concat(["https://${azurerm_static_web_app.site.default_host_name}"], var.extra_cors_origins))
      }
      env {
        name  = "APP_COSMOS_ENDPOINT"
        value = data.azurerm_cosmosdb_account.main.endpoint
      }
      env {
        name  = "APP_COSMOS_DATABASE"
        value = var.name
      }
      env {
        name  = "APP_APPCONFIG_ENDPOINT"
        value = data.azurerm_app_configuration.main.endpoint
      }
      env {
        name  = "APP_KEY_VAULT_URI"
        value = data.azurerm_key_vault.main.vault_uri
      }
      env {
        # DefaultAzureCredential picks the user-assigned identity from this.
        name  = "AZURE_CLIENT_ID"
        value = azurerm_user_assigned_identity.api.client_id
      }

      env {
        name  = "APPLICATIONINSIGHTS_CONNECTION_STRING"
        value = azurerm_application_insights.api.connection_string
      }
    }
  }

  ingress {
    external_enabled = true
    target_port      = var.api_port

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  lifecycle {
    # The deploy pipeline (AND-6) sets the image and the GHCR pull registry (with its password
    # secret); Terraform only owns the shape of the app. Without this, an apply would drop the
    # registry and the API could no longer pull its image.
    ignore_changes = [
      template[0].container[0].image,
      registry,
      secret,
    ]
  }
}

# --- What the API identity may do (least privilege, data plane only) ---

resource "azurerm_cosmosdb_sql_role_assignment" "api_data" {
  resource_group_name = data.azurerm_resource_group.persistent.name
  account_name        = data.azurerm_cosmosdb_account.main.name
  # Built-in "Cosmos DB Built-in Data Contributor"
  role_definition_id = "${data.azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id       = azurerm_user_assigned_identity.api.principal_id
  scope              = data.azurerm_cosmosdb_account.main.id
}

resource "azurerm_role_assignment" "api_appconfig" {
  scope                = data.azurerm_app_configuration.main.id
  role_definition_name = "App Configuration Data Reader"
  principal_id         = azurerm_user_assigned_identity.api.principal_id
}

resource "azurerm_role_assignment" "api_keyvault" {
  scope                = data.azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.api.principal_id
}

# --- Feature flag for this environment (label = environment) ---

resource "azurerm_app_configuration_feature" "blog" {
  configuration_store_id = data.azurerm_app_configuration.main.id
  name                   = "blog"
  label                  = var.environment
  description            = "Show the blog section and routes."
  enabled                = false

  lifecycle {
    # Flipped by hand (portal or `az appconfig feature enable`), not by Terraform.
    ignore_changes = [enabled]
  }
}

# --- Monitoring: workspace-based Application Insights + optional availability tests ---

resource "azurerm_application_insights" "api" {
  name                 = "appi-${local.suffix}"
  location             = azurerm_resource_group.app.location
  resource_group_name  = azurerm_resource_group.app.name
  workspace_id         = data.azurerm_log_analytics_workspace.main.id
  application_type     = "web"
  daily_data_cap_in_gb = 0.1
  retention_in_days    = 30
  tags                 = local.tags
}

resource "azurerm_application_insights_standard_web_test" "site" {
  count                   = var.enable_availability_tests ? 1 : 0
  name                    = "webtest-${local.suffix}-site"
  location                = azurerm_resource_group.app.location
  resource_group_name     = azurerm_resource_group.app.name
  application_insights_id = azurerm_application_insights.api.id
  geo_locations           = ["emea-nl-ams-azr"]
  frequency               = 900
  timeout                 = 30
  enabled                 = true
  tags                    = local.tags

  request {
    url = "https://${azurerm_static_web_app.site.default_host_name}/"
  }

  validation_rules {
    expected_status_code = 200
  }
}

resource "azurerm_application_insights_standard_web_test" "api_health" {
  count                   = var.enable_availability_tests ? 1 : 0
  name                    = "webtest-${local.suffix}-api"
  location                = azurerm_resource_group.app.location
  resource_group_name     = azurerm_resource_group.app.name
  application_insights_id = azurerm_application_insights.api.id
  geo_locations           = ["emea-nl-ams-azr"]
  frequency               = 900
  timeout                 = 30
  enabled                 = true
  tags                    = local.tags

  request {
    url = "https://${azurerm_container_app.api.ingress[0].fqdn}${var.api_health_path}"
  }

  validation_rules {
    expected_status_code = 200
  }
}

resource "azurerm_monitor_metric_alert" "availability" {
  count               = var.enable_availability_tests ? 1 : 0
  name                = "alert-${local.suffix}-availability"
  resource_group_name = azurerm_resource_group.app.name
  scopes              = [azurerm_application_insights.api.id]
  description         = "Alert when ${var.environment} site or API availability drops below 100%."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = local.tags

  criteria {
    metric_namespace = "Microsoft.Insights/components"
    metric_name      = "availabilityResults/availabilityPercentage"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 100
  }

  action {
    action_group_id = data.azurerm_monitor_action_group.alerts.id
  }
}
