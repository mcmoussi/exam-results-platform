resource "azurerm_application_insights" "main" {
  name                = "appi-exam-results"
  location            = var.location
  resource_group_name = var.resource_group_name
  application_type    = "other"

  workspace_id = azurerm_log_analytics_workspace.main.id

  retention_in_days   = 30
  sampling_percentage = 100

  tags = local.tags
}
