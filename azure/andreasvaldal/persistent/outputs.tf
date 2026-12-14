output "resource_group_name" {
  value = azurerm_resource_group.persistent.name
}

output "cosmos_account_name" {
  value = azurerm_cosmosdb_account.main.name
}

output "cosmos_endpoint" {
  value = azurerm_cosmosdb_account.main.endpoint
}

output "key_vault_name" {
  value = azurerm_key_vault.main.name
}

output "app_configuration_name" {
  value = azurerm_app_configuration.main.name
}

output "app_configuration_endpoint" {
  value = azurerm_app_configuration.main.endpoint
}
