data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "tfstate" {
  name     = "rg-andreasvaldal-tfstate"
  location = var.location
  tags     = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  tags = {
    project    = "andreasvaldal"
    managed_by = "terraform"
    stack      = "bootstrap"
  }
}

# State can contain secrets, so this account is locked down:
# no shared keys (Entra ID only), no public blob access, TLS 1.2, versioning + soft delete.
resource "azurerm_storage_account" "tfstate" {
  name                            = var.state_storage_account_name
  resource_group_name             = azurerm_resource_group.tfstate.name
  location                        = azurerm_resource_group.tfstate.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  tags                            = local.tags

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

# Whoever runs bootstrap (Andreas) can read and write state with their Entra ID login.
# The GitHub Actions identity gets the same role in AND-6.
resource "azurerm_role_assignment" "state_admin" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
