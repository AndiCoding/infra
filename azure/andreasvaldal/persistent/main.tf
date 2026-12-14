# The persistent stack holds everything that must survive `terraform destroy`
# of an app environment: the blog data, secrets and feature flags.
# Every resource here has prevent_destroy, so deleting it takes a deliberate code change.

data "azurerm_client_config" "current" {}

locals {
  tags = {
    project    = var.name
    managed_by = "terraform"
    stack      = "persistent"
  }
}

resource "azurerm_resource_group" "persistent" {
  name     = "rg-${var.name}-persistent"
  location = var.location
  tags     = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

# --- Cosmos DB (free tier: 1000 RU/s and 25 GB free, one per subscription) ---

resource "azurerm_cosmosdb_account" "main" {
  name                          = "cosmos-${var.name}"
  resource_group_name           = azurerm_resource_group.persistent.name
  location                      = azurerm_resource_group.persistent.location
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  free_tier_enabled             = true
  local_authentication_enabled  = false # Entra ID / managed identity only, no keys
  public_network_access_enabled = true
  tags                          = local.tags

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = azurerm_resource_group.persistent.location
    failover_priority = 0
  }

  backup {
    type = "Continuous"
    tier = "Continuous7Days"
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_cosmosdb_sql_database" "main" {
  name                = var.name
  resource_group_name = azurerm_resource_group.persistent.name
  account_name        = azurerm_cosmosdb_account.main.name
  throughput          = 1000 # shared by all containers; exactly the free-tier allowance

  lifecycle {
    prevent_destroy = true
  }
}

# One container for staging and prod: each post has status draft | published,
# and prod only ever returns published posts.
resource "azurerm_cosmosdb_sql_container" "posts" {
  name                = "posts"
  resource_group_name = azurerm_resource_group.persistent.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/slug"]

  unique_key {
    paths = ["/slug"]
  }

  lifecycle {
    prevent_destroy = true
  }
}

# --- Key Vault (RBAC, purge protection) ---

resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.name}"
  resource_group_name        = azurerm_resource_group.persistent.name
  location                   = azurerm_resource_group.persistent.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 30
  tags                       = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

# --- App Configuration (free tier, one per subscription): runtime feature flags ---

resource "azurerm_app_configuration" "main" {
  name                = "appcs-${var.name}"
  resource_group_name = azurerm_resource_group.persistent.name
  location            = azurerm_resource_group.persistent.location
  sku                 = "free"
  local_auth_enabled  = false # Entra ID only, no access keys
  tags                = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

# Lets whoever runs Terraform manage feature flags and secrets through the data plane.
resource "azurerm_role_assignment" "operator_appconfig" {
  scope                = azurerm_app_configuration.main.id
  role_definition_name = "App Configuration Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "operator_keyvault" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}
