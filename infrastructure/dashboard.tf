locals {
  dashboard_queries = [
    {
      title         = "Service Overview - Last 24 Hours"
      visualization = "table"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where Name !contains "/synthetic/"
        | summarize
            TotalRequests = sum(ItemCount),
            SuccessfulRequests = sumif(ItemCount, toint(ResultCode) between (200 .. 299)),
            ClientErrors = sumif(ItemCount, toint(ResultCode) between (400 .. 499)),
            ServerErrors = sumif(ItemCount, toint(ResultCode) between (500 .. 599)),
            AverageLatencyMs = round(avg(DurationMs), 2),
            P95LatencyMs = round(percentile(DurationMs, 95), 2)
        | extend Non5xxRatePercent = iff(
            TotalRequests > 0,
            round(100.0 * (TotalRequests - ServerErrors) / TotalRequests, 3),
            real(null)
          )
      KQL
    },
    {
      title         = "Traffic - Requests per Minute"
      visualization = "timechart"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where Name !contains "/synthetic/"
        | summarize Requests = sum(ItemCount)
          by bin(TimeGenerated, 1m)
        | order by TimeGenerated asc
      KQL
    },
    {
      title         = "API Response Time - P50, P95 and P99 (ms)"
      visualization = "timechart"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where Name contains "/api/results"
        | summarize
            P50 = round(percentile(DurationMs, 50), 2),
            P95 = round(percentile(DurationMs, 95), 2),
            P99 = round(percentile(DurationMs, 99), 2)
          by bin(TimeGenerated, 1m)
        | order by TimeGenerated asc
      KQL
    },
    {
      title         = "HTTP Status Code Distribution"
      visualization = "piechart"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where Name !contains "/synthetic/"
        | summarize Requests = sum(ItemCount)
          by ResultCode
        | order by Requests desc
      KQL
    },
    {
      title         = "Error Monitoring - HTTP 4xx and 5xx"
      visualization = "timechart"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where Name !contains "/synthetic/"
        | summarize
            HTTP4xx = sumif(ItemCount, toint(ResultCode) between (400 .. 499)),
            HTTP5xx = sumif(ItemCount, toint(ResultCode) between (500 .. 599))
          by bin(TimeGenerated, 1m)
        | order by TimeGenerated asc
      KQL
    },
    {
      title         = "Deployment History - Observed Application Versions"
      visualization = "table"
      query         = <<-KQL
        AppTraces
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | extend Log = parse_json(Message)
        | extend Version = tostring(Log.version)
        | where isnotempty(Version)
        | where tostring(Log.environment) == "production"
        | summarize
            LogEntries = count(),
            FirstSeen = min(TimeGenerated),
            LastSeen = max(TimeGenerated)
          by Version
        | order by LastSeen desc
      KQL
    },
    {
      title         = "Incident Investigation - Latest HTTP 5xx Errors"
      visualization = "table"
      query         = <<-KQL
        AppRequests
        | where TimeGenerated > ago(24h)
        | where AppRoleName == "exam-results"
        | where toint(ResultCode) between (500 .. 599)
        | extend Source = iff(
            Name contains "/synthetic/",
            "Synthetic Test",
            "Application"
          )
        | project
            TimeGenerated,
            Source,
            Name,
            ResultCode,
            DurationMs,
            OperationId
        | order by TimeGenerated desc
        | take 50
      KQL
    }
  ]
}

resource "azurerm_application_insights_workbook" "sre_dashboard" {
  name                = uuidv5("url", "${azurerm_log_analytics_workspace.main.id}/exam-results-sre")
  resource_group_name = var.resource_group_name
  location            = var.location

  display_name = "Exam Results - SRE Dashboard"
  category     = "workbook"
  source_id    = lower(azurerm_log_analytics_workspace.main.id)

  data_json = jsonencode({
    version = "Notebook/1.0"

    items = concat(
      [
        {
          type = 1
          name = "overview"
          content = {
            json = "# Exam Results - SRE Dashboard\n\nApplication reliability, API performance and deployment traceability.\n\n**Environment:** Production | **Region:** West Europe | **Time range:** Last 24 hours"
          }
        }
      ],
      [
        for index, panel in local.dashboard_queries : {
          type = 3
          name = "query-${index}"
          content = merge(
            {
              version      = "KqlItem/1.0"
              title        = panel.title
              query        = panel.query
              size         = 0
              queryType    = 0
              resourceType = "microsoft.operationalinsights/workspaces"

              timeContext = {
                durationMs = 86400000
              }

              crossComponentResources = [
                azurerm_log_analytics_workspace.main.id
              ]
            },
            panel.visualization == "table" ? {} : {
              visualization = panel.visualization
            }
          )
        }
      ]
    )

    fallbackResourceIds = [
      azurerm_log_analytics_workspace.main.id
    ]

    isLocked = false

    "$schema" = "https://github.com/Microsoft/Application-Insights-Workbooks/blob/master/schema/workbook.json"
  })

  tags = local.tags
}
