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

# No Log Analytics workspace on purpose: it is the one piece here that costs money.
resource "azurerm_container_app_environment" "main" {
  name                = "cae-${local.suffix}"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location
  tags                = local.tags
}

resource "azurerm_container_app" "api" {
  name                         = "ca-${local.suffix}-api"
  resource_group_name          = azurerm_resource_group.app.name
  container_app_environment_id = azurerm_container_app_environment.main.id
  revision_mode                = "Single"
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
        value = "https://${azurerm_static_web_app.site.default_host_name}"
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
    # The deploy pipeline sets the image; Terraform only owns the shape of the app.
    ignore_changes = [template[0].container[0].image]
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
