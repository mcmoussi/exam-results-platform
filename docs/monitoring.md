# Monitoring and Incident Detection Runbook

## 1. Monitoring Architecture

```mermaid
flowchart TD
    API["FastAPI Application"]
    OTEL["OpenTelemetry"]
    AI["Application Insights"]
    LAW["Log Analytics Workspace"]
    KQL["KQL Queries"]
    Workbook["SRE Dashboard"]
    Rules["HTTP 5xx Alert Rule"]
    AG["Action Group"]
    Mail["Operations Email"]

    API --> OTEL
    OTEL --> AI
    AI --> LAW
    LAW --> KQL
    KQL --> Workbook
    KQL --> Rules
    Rules --> AG
    AG --> Mail
```

## 2. Monitoring Strategy

### White-box monitoring

Internal application telemetry provides visibility into:

- HTTP requests and response codes.
- Application processing duration.
- Structured application logs.
- Application versions.
- Request and operation identifiers.
- Container resource utilization.

### Black-box monitoring

Post-deployment smoke tests and k6 exercise the application
through its public HTTPS endpoint.

These tests validate externally observable behavior.

Continuous external availability monitoring remains a future
improvement.

## 3. Golden Signals

| Signal | Measurement | Source |
|---|---|---|
| Latency | P50, P95 and P99 | Application Insights and k6 |
| Traffic | Requests per minute | AppRequests |
| Errors | HTTP 4xx and 5xx | AppRequests |
| Saturation | CPU, memory and replicas | Container Apps metrics |

Application Insights measures server-side processing duration.

k6 measurements provide an external HTTP client perspective.

## 4. Structured Logging

Application logs are emitted as JSON.

Example:

```json
{
  "request_id": "74d0f708-6b3d-4e84-9efb-2bf349861d67",
  "method": "GET",
  "route": "/api/results/{candidate_id}",
  "status_code": 404,
  "duration_ms": 0.42,
  "environment": "production",
  "version": "39afbae74f775abdb88b8c1a2b2df2c642d3b160"
}
```

Route templates reduce the exposure of candidate identifiers
within custom application logs.

The request identifier is returned through the X-Request-ID
response header.

OperationId supports correlation between application requests
and associated telemetry.

## 5. Azure Monitor Alert Configuration

| Parameter | Value |
|---|---|
| Alert rule | alert-exam-results-http-5xx |
| Severity | Sev2 |
| Data source | Log Analytics |
| Table | AppRequests |
| Evaluation frequency | 1 minute |
| Evaluation window | 5 minutes |
| Threshold | At least 5 matching records |
| Action Group | ag-exam-results |
| Notification | Email |
| Automatic mitigation | Enabled |

Alert query:

```kusto
AppRequests
| where AppRoleName == "exam-results"
| where toint(ResultCode) between (500 .. 599)
```

The threshold is configured using the Count aggregation method.

This rule detects repeated server-side errors.

A complete absence of incoming telemetry would require separate
availability monitoring.

## 6. Operational Dashboard

Open Azure Monitor Workbooks and select:

**Exam Results - SRE Dashboard**

The Workbook is provisioned through Terraform.

| Panel | Purpose |
|---|---|
| Service Overview | Global application indicators |
| Traffic | Request volume over time |
| API Response Time | Latency percentiles |
| HTTP Status Code Distribution | Response code breakdown |
| Error Monitoring | Client and server errors |
| Deployment History | Observed application versions |
| Incident Investigation | Latest server errors and correlation IDs |

All seven panels were opened successfully during validation.

Synthetic test traffic is excluded from business performance
indicators and retained in the incident investigation panel.

[Dashboard Terraform configuration](../infrastructure/dashboard.tf)

## 7. Incident Investigation Queries

### HTTP errors

```kusto
AppRequests
| where TimeGenerated > ago(30m)
| where AppRoleName == "exam-results"
| where toint(ResultCode) between (500 .. 599)
| project TimeGenerated, Name, ResultCode, DurationMs, OperationId
| order by TimeGenerated desc
```

### Error rate

```kusto
AppRequests
| where TimeGenerated > ago(30m)
| where AppRoleName == "exam-results"
| where Name !contains "/synthetic/"
| summarize
    Total = sum(ItemCount),
    Errors = sumif(ItemCount, toint(ResultCode) between (500 .. 599))
    by bin(TimeGenerated, 1m)
| extend ErrorRatePercent = round(100.0 * Errors / Total, 3)
| order by TimeGenerated desc
```

### Request latency

```kusto
AppRequests
| where TimeGenerated > ago(1h)
| where AppRoleName == "exam-results"
| where Name contains "/api/results"
| summarize
    P50 = percentile(DurationMs, 50),
    P95 = percentile(DurationMs, 95),
    P99 = percentile(DurationMs, 99)
    by bin(TimeGenerated, 1m)
| order by TimeGenerated desc
```

### Request and trace correlation

```kusto
AppRequests
| where TimeGenerated > ago(1h)
| where AppRoleName == "exam-results"
| where isnotempty(OperationId)
| where OperationId != "00000000000000000000000000000000"
| project TimeGenerated, Name, ResultCode, OperationId
| join kind=leftouter (
    AppTraces
    | where TimeGenerated > ago(1h)
    | where AppRoleName == "exam-results"
    | project OperationId, Message
) on OperationId
| order by TimeGenerated desc
| take 50
```

## 8. Synthetic Incident Exercise

### Objective

Validate the telemetry collection, alert evaluation and email
notification chain using controlled HTTP 500 responses.

### Method

A temporary local FastAPI instance was configured to export
OpenTelemetry data to the existing Application Insights resource.

A temporary synthetic endpoint generated HTTP 500 responses.

No synthetic failure endpoint was added to the deployed
application or committed to the application source code.

### Results

| Indicator | Observed value |
|---|---|
| Exercise date | December 21, 2026 |
| Requested synthetic errors | 10 |
| Errors observed in Log Analytics | 9 |
| First observed error | 14:16:34 UTC |
| Last observed error | 14:16:50 UTC |
| Alert fired | 14:17:36 UTC |
| Observed detection time | Approximately 62 seconds |
| Severity | Sev2 |
| Email notification | Received |

The actual Azure Monitor alert rule was triggered successfully.

The difference between generated and observed telemetry records
requires further investigation before assuming complete ingestion.

The exercise validates monitoring and notification behavior.

It does not establish application availability during a production
failure.

## 9. Incident Response Procedure

When an HTTP 5xx alert is received:

1. Confirm the affected resource and alert severity.
2. Check public endpoint accessibility.
3. Review the error rate and affected endpoints.
4. Identify the active application version.
5. Inspect recent deployments and infrastructure changes.
6. Review correlated requests and application traces.
7. Check replica health, CPU and memory utilization.
8. Determine whether rollback is appropriate.
9. Execute the recovery procedure when required.
10. Verify application functionality and monitor recovery.
11. Record the incident timeline and corrective actions.

## 10. Proposed Reliability Objectives

The following objectives are proposed starting points for future
agreement with business stakeholders.

| Indicator | Proposed objective |
|---|---|
| Successful valid result consultations | 99.9% over 30 days |
| API P95 latency | Below 500 ms |
| API P99 latency | Below 1 second |
| Detection time for qualifying incidents | Below 5 minutes |
| Recovery time objective | Below 10 minutes |

Long-term availability objectives require continuous measurements
and an agreed definition of eligible requests.

The current load test and recovery exercise provide initial
validation evidence.

## 11. Operational Considerations

- Verify email recipients when configuring new Action Groups.
- Test notification delivery after configuration changes.
- Monitor telemetry ingestion volume and associated costs.
- Review alert thresholds against actual traffic patterns.
- Introduce external synthetic availability monitoring.
- Review registry token expiration before scheduled operations.

