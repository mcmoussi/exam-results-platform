variable "alert_email" {
  description = "Email address for Azure Monitor notifications"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+\\.[^@ ]+$", var.alert_email))
    error_message = "A valid notification email address is required."
  }
}

resource "azurerm_monitor_action_group" "main" {
  name                = "ag-exam-results"
  resource_group_name = var.resource_group_name
  short_name          = "examresults"
  enabled             = true

  email_receiver {
    name                    = "operations"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }

  tags = local.tags
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "http_5xx" {
  name                = "alert-exam-results-http-5xx"
  resource_group_name = var.resource_group_name
  location            = var.location

  display_name = "Exam Results - HTTP 5xx errors"
  description  = "Detect at least five HTTP server errors within five minutes."

  enabled                 = true
  severity                = 2
  evaluation_frequency    = "PT1M"
  window_duration         = "PT5M"
  auto_mitigation_enabled = true

  scopes = [
    azurerm_log_analytics_workspace.main.id
  ]

  criteria {
    query = <<-QUERY
      AppRequests
      | where AppRoleName == "exam-results"
      | where toint(ResultCode) between (500 .. 599)
    QUERY

    time_aggregation_method = "Count"
    operator                = "GreaterThanOrEqual"
    threshold               = 5

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [
      azurerm_monitor_action_group.main.id
    ]
  }

  tags = local.tags

  depends_on = [
    azurerm_application_insights.main
  ]
}
