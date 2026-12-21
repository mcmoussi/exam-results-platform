output "app_url" {
  description = "Public HTTPS application URL"
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}"
}

output "container_app_name" {
  description = "Azure Container App name"
  value       = azurerm_container_app.main.name
}

output "container_app_id" {
  description = "Azure Container App resource ID"
  value       = azurerm_container_app.main.id
}

output "container_environment_name" {
  description = "Azure Container Apps environment name"
  value       = azurerm_container_app_environment.main.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace customer ID"
  value       = azurerm_log_analytics_workspace.main.workspace_id
}

output "application_version" {
  description = "Deployed application Git commit SHA"
  value       = split(":", var.container_image)[1]
}
