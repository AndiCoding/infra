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

output "log_analytics_workspace_name" {
  value = azurerm_log_analytics_workspace.main.name
}

output "action_group_id" {
  value = azurerm_monitor_action_group.alerts.id
}

output "portal_dashboard_id" {
  value = azurerm_portal_dashboard.overview.id
}
