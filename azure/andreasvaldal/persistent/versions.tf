terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Created by ../bootstrap. Authenticates with Entra ID (no storage keys).
  backend "azurerm" {
    resource_group_name  = "rg-andreasvaldal-tfstate"
    storage_account_name = "standreasvaldaltfstate"
    container_name       = "tfstate"
    key                  = "persistent.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  # Subscription comes from ARM_SUBSCRIPTION_ID or `az account show`, never from code.
  features {
    key_vault {
      purge_soft_delete_on_destroy = false
    }
  }
}
