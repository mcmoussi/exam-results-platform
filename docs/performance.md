# Performance and Scalability Report

## 1. Objective

This performance test evaluates the application's reliability,
responsiveness and horizontal autoscaling behavior under increasing
traffic.

The main objectives are:

- Measure application response times.
- Validate functional correctness under concurrent requests.
- Monitor HTTP error rates.
- Verify automatic horizontal scaling.
- Evaluate resource allocation during traffic fluctuations.
- Identify potential production limitations.

## 2. Test Environment

| Component | Configuration |
|---|---|
| Cloud provider | Microsoft Azure |
| Region | West Europe |
| Hosting | Azure Container Apps |
| Workload profile | Consumption |
| Application | Python / FastAPI |
| Container registry | Private Docker Hub |
| Infrastructure management | Terraform |
| Load testing tool | Grafana k6 v2.4.0 |
| CPU per replica | 0.25 vCPU |
| Memory per replica | 0.5 GiB |
| Minimum replicas | 0 |
| Maximum replicas | 3 |
| HTTP concurrency target | 10 |
| Scaling cooldown | 300 seconds |
| Monitoring | Application Insights and Log Analytics |
| Transport | HTTPS |
| Tested revision | ca-exam-results--0000002 |
| Test date | 2026-12-21 |

## 3. Workload Scenario

The test simulates users consulting exam results through the public
HTTPS endpoint.

Each virtual user randomly selects an existing candidate ID,
performs an HTTP request, validates the response and waits one
second before starting the next iteration.

### Target endpoint

```http
GET /api/results/{candidate_id}
```

### Load profile

| Stage | Duration | Target virtual users |
|---|---:|---:|
| Initial ramp-up | 30 seconds | 10 |
| Moderate traffic | 1 minute | 30 |
| Increasing traffic | 1 minute | 60 |
| High traffic | 1 minute | 100 |
| Sustained peak traffic | 1 minute 30 seconds | 100 |
| Ramp-down | 30 seconds | 0 |

Total configured duration: 5 minutes and 30 seconds.

Peak workload: 100 virtual users.

The test uses a closed workload model. Each virtual user waits
for the previous iteration to complete before starting another one.

### Functional validation

Each HTTP response is validated against four conditions:

- HTTP status code equals 200.
- The returned candidate ID matches the requested candidate ID.
- The score is a valid number between 0 and 20.
- The exam status is either Passed or Failed.

These checks help detect functional regressions even when the API
returns a successful HTTP status code.

## 4. Acceptance Criteria

The following thresholds were defined before test execution.

| Metric | Acceptance threshold |
|---|---:|
| HTTP failure rate | < 1% |
| P95 response time | < 500 ms |
| P99 response time | < 1000 ms |
| Functional check success rate | > 99% |

These thresholds represent engineering objectives for the exercise.

The HTTP failure threshold includes an automatic abort mechanism
with an initial evaluation delay of 30 seconds.

## 5. Execution

### Prerequisites

- k6 installed locally.
- Azure CLI authenticated.
- Terraform backend initialized.
- Application successfully deployed.
- Deployment smoke tests completed.

### Retrieve the application URL

```bash
export APP_URL=$(terraform -chdir=infrastructure output -raw app_url)
```

### Execute the load test

Run the following command from the repository root:

```bash
set -o pipefail

k6 run \
  -e BASE_URL="$APP_URL" \
  --no-color \
  --quiet \
  load-tests/load-test.js \
  2>&1 | tee docs/load-test-results.txt
```

### Monitor autoscaling

In a separate terminal:

```bash
while true; do
  date -u +"%Y-%m-%dT%H:%M:%SZ"

  az containerapp revision list \
    --name ca-exam-results \
    --resource-group CAPGEMINI-INTERVIEW \
    --query "[?properties.active].{
      Revision:name,
      Replicas:properties.replicas,
      Health:properties.healthState,
      Traffic:properties.trafficWeight
    }" \
    -o table

  sleep 15
done | tee docs/autoscaling.txt
```

Stop the monitoring loop with Ctrl+C after observing the
post-test scaling behavior.

## 6. Performance Results

### General results

| Metric | Observed value |
|---|---:|
| Total HTTP requests | 18,927 |
| Successful HTTP requests | 18,927 |
| Failed HTTP requests | 0 |
| HTTP failure rate | 0.00% |
| Average throughput | 57.21 requests/s |
| Maximum virtual users | 100 |
| Completed iterations | 18,927 |
| Total functional checks | 75,708 |
| Successful checks | 75,708 |
| Failed checks | 0 |
| Data received | 5.0 MB |
| Data sent | 886 KB |
| k6 exit code | 0 |

### HTTP request duration

| Metric | Observed value |
|---|---:|
| Minimum | 14.94 ms |
| Average | 19.56 ms |
| Median (P50) | 18.51 ms |
| P90 | 20.97 ms |
| P95 | 22.88 ms |
| P99 | 44.17 ms |
| Maximum | 288.91 ms |

### Threshold validation

| Metric | Expected | Observed | Result |
|---|---:|---:|---|
| HTTP failure rate | < 1% | 0.00% | PASS |
| P95 response time | < 500 ms | 22.88 ms | PASS |
| P99 response time | < 1000 ms | 44.17 ms | PASS |
| Functional checks | > 99% | 100% | PASS |

All configured performance thresholds were satisfied.

## 7. Horizontal Autoscaling

Azure Container Apps is configured with HTTP concurrency-based
horizontal autoscaling.

The application can scale between zero and three replicas,
with a concurrency target of ten HTTP requests per replica.

### Observed scaling behavior

The following observations were collected through Azure CLI.

All timestamps are expressed in UTC.

| Timestamp | Replicas | Health | Traffic |
|---|---:|---|---:|
| 13:14:27 | 1 | Healthy | 100% |
| 13:15:01 | 1 | Healthy | 100% |
| 13:15:35 | 1 | Healthy | 100% |
| 13:15:52 | 2 | Healthy | 100% |
| 13:16:09 | 3 | Healthy | 100% |
| 13:17:16 | 3 | Healthy | 100% |
| 13:18:24 | 3 | Healthy | 100% |
| 13:19:16 | 3 | Healthy | 100% |
| 13:21:49 | 3 | Healthy | 100% |
| 13:23:29 | 3 | Healthy | 100% |
| 13:25:28 | 3 | Healthy | 100% |
| 13:25:45 | 1 | Healthy | 100% |

### Scaling lifecycle

```mermaid
flowchart TD
    A["Initial workload - 1 replica"]
    B["Increasing workload - 2 replicas"]
    C["Peak workload - 3 replicas"]
    D["Post-test stabilization - 3 replicas"]
    E["Reduced workload - 1 replica"]

    A --> B
    B --> C
    C --> D
    D --> E
```

### Scale-out analysis

The application successfully scaled from one to three replicas
during the increasing workload.

The active revision remained healthy throughout the recorded
observations.

No HTTP failures were observed during the load test.

The scaling process required no manual intervention or additional
infrastructure deployment.

### Scale-down analysis

After the workload ended, Azure Container Apps temporarily
maintained three replicas before reducing capacity.

At 13:25:45 UTC, the number of running replicas decreased
from three to one between consecutive observations.

This demonstrates automatic resource reduction following a
decrease in application traffic.

### Scale-to-zero

The application is configured with zero minimum replicas.

A zero-replica state was observed before the load test,
demonstrating the platform's ability to release compute capacity
during idle periods.

## 8. Startup Latency

Azure Container Apps supports scale-to-zero using the Consumption
workload profile.

When no replica is available, the first incoming request may
experience additional latency while a new replica starts.

### Observed sequential requests

| Request | HTTP status | Total duration |
|---|---:|---:|
| 1 | 200 | 122.59 ms |
| 2 | 200 | 136.72 ms |
| 3 | 200 | 121.42 ms |
| 4 | 200 | 118.53 ms |
| 5 | 200 | 123.99 ms |

All five requests completed successfully.

The measurements show consistent response times. A cold start
cannot be conclusively established because the replica count was
not confirmed immediately before the first request.

### Architectural trade-off

Scale-to-zero helps optimize compute consumption for intermittent
workloads.

For latency-sensitive production environments, maintaining at least
one active replica should be considered.

For business-critical workloads, additional replicas and
availability-zone redundancy should also be evaluated.

### Reproduction procedure

```bash
for i in {1..5}; do
  curl -sS -o /dev/null \
    --max-time 90 \
    -w "Request $i | HTTP %{http_code} | DNS %{time_namelookup}s | TTFB %{time_starttransfer}s | Total %{time_total}s\n" \
    "$APP_URL/api/results/100001"

  sleep 1
done
```

For controlled cold start measurements, confirm zero running
replicas immediately before executing the first request.

## 9. Observability

Application telemetry is collected using OpenTelemetry,
Azure Application Insights and Log Analytics.

The following KQL query provides server-side performance
measurements for the workload.

```kusto
AppRequests
| where TimeGenerated > ago(30m)
| where AppRoleName == "exam-results"
| where Name contains "/api/results"
| summarize
    TotalRequests = sum(ItemCount),
    ServerErrors = sumif(
        ItemCount,
        toint(ResultCode) between (500 .. 599)
    ),
    AverageMs = round(avg(DurationMs), 2),
    P95 = round(percentile(DurationMs, 95), 2),
    P99 = round(percentile(DurationMs, 99), 2)
  by bin(TimeGenerated, 1m)
| order by TimeGenerated asc
```

### Client-side and server-side measurements

k6 measures HTTP request duration from the load generator,
including request transmission, waiting and response reception.

Application Insights measures application-side request processing.

Comparing both measurements helps investigate network latency,
ingress overhead and application processing bottlenecks.

DNS resolution and connection establishment are measured separately
by k6 and excluded from its http_req_duration metric.

## 10. SRE Analysis

The performance evaluation follows the four Golden Signals
of Site Reliability Engineering.

| Golden signal | Measurement | Observation |
|---|---|---|
| Latency | P95 and P99 | 22.88 ms and 44.17 ms |
| Traffic | HTTP requests per second | 57.21 average requests/s |
| Errors | HTTP failure rate | 0.00% |
| Saturation | Replica capacity | Maximum of 3 replicas reached |

Reaching the configured replica limit indicates that no additional
horizontal scaling capacity was available under the current policy.

CPU utilization, memory utilization and request concurrency should
also be analyzed before concluding that the service was saturated.

## 11. Limitations

The current performance test has several limitations:

- Traffic was generated from a single load generator.
- The test duration was limited to five minutes and thirty seconds.
- The application uses a small in-memory dataset.
- No external database dependency is involved.
- The workload focuses on successful result consultations.
- The maximum sustainable throughput remains unknown.
- Long-running memory behavior has not been evaluated.
- Regional failure and disaster recovery were not tested.

The results demonstrate application behavior under the tested
conditions. Further testing is required before defining production
capacity commitments.

## 12. Potential Improvements

| Improvement | Expected benefit |
|---|---|
| Stress testing | Identify capacity limits |
| Spike testing | Evaluate sudden traffic increases |
| Soak testing | Detect memory leaks and degradation |
| Distributed load generation | Simulate geographically distributed users |
| Minimum active replicas | Reduce startup latency |
| Synthetic monitoring | Detect external accessibility failures |
| CPU and memory dashboards | Improve saturation analysis |
| Automated performance gates | Detect performance regressions |
| Database performance testing | Evaluate persistent storage dependencies |
| Multi-zone deployment | Improve infrastructure resilience |

## 13. Test Evidence

| File | Description |
|---|---|
| [Load test script](../load-tests/load-test.js) | k6 workload and acceptance thresholds |
| [Load test results](load-test-results.txt) | Raw k6 execution results |
| [Autoscaling observations](autoscaling.txt) | Azure replica count and health observations |
| [Startup measurements](cold-start.txt) | Sequential HTTP latency measurements |

## 14. Conclusion

The application successfully handled 18,927 HTTP requests during
the configured load test, with a peak of 100 virtual users.

All 75,708 functional checks passed.

The observed HTTP failure rate was 0%, with a P95 response time
of 22.88 ms and a P99 response time of 44.17 ms.

Azure Container Apps automatically increased the number of running
replicas from one to three during the workload and subsequently
reduced the replica count to one.

The active revision remained healthy throughout the recorded
observations.

The results demonstrate successful horizontal scale-out,
automatic scale-down and compliance with all predefined
performance thresholds under the tested workload.
