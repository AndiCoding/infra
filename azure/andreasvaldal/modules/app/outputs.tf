output "site_url" {
  value = "https://${azurerm_static_web_app.site.default_host_name}"
}

output "static_web_app_name" {
  value = azurerm_static_web_app.site.name
}

output "api_url" {
  value = "https://${azurerm_container_app.api.ingress[0].fqdn}"
}

output "container_app_name" {
  value = azurerm_container_app.api.name
}

output "resource_group_name" {
  value = azurerm_resource_group.app.name
}

output "application_insights_name" {
  value = azurerm_application_insights.api.name
}
