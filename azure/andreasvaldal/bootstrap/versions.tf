terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Bootstrap keeps its own state locally (git-ignored): it creates the storage
  # account that every other stack uses as its backend. If the local state is
  # lost, re-import the three resources; nothing else depends on it.
}

provider "azurerm" {
  # Subscription comes from ARM_SUBSCRIPTION_ID or `az account show`, never from code.
  features {}
  storage_use_azuread = true
}
