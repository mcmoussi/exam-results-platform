# Application Rollback Runbook

## 1. Purpose

Restore a previously validated application version following
a faulty deployment or a significant service degradation.

The recovery workflow uses an existing Docker image, GitHub Actions,
Terraform and Azure Container Apps.

## 2. Recovery Architecture

```mermaid
flowchart TD
    Operator["Operator"]
    Workflow["Manual GitHub Actions Workflow"]
    Git["Validate Git Commit"]
    Image["Verify Private Docker Image"]
    Plan["Generate Terraform Plan"]
    Guard["Validate Allowed Changes"]
    Mode{"Dry run?"}
    Review["Review Plan"]
    Apply["Apply Saved Plan"]
    Revision["New Container Apps Revision"]
    Tests["Recovery Smoke Tests"]
    Result["Recovery Summary"]

    Operator --> Workflow
    Workflow --> Git
    Git --> Image
    Image --> Plan
    Plan --> Guard
    Guard --> Mode
    Mode -->|Yes| Review
    Mode -->|No| Apply
    Apply --> Revision
    Revision --> Tests
    Tests --> Result
```

## 3. Rollback Principles

Every published image is tagged with the full Git commit SHA.

The rollback procedure reuses an existing image and preserves
the Git repository history.

Terraform applies the application version change and maintains
the remote infrastructure state.

The workflow does not rebuild the application.

## 4. When to Roll Back

Consider rollback when a recent release introduces:

- Increased HTTP 5xx errors.
- Significant latency degradation.
- Incorrect business results.
- Container startup failures.
- Readiness failures.
- Failed deployment smoke tests.

Investigate the probable root cause before initiating recovery.

External dependencies, DNS failures and infrastructure incidents
may require different remediation actions.

## 5. Safety Controls

| Control | Purpose |
|---|---|
| Manual dispatch | Explicit recovery decision |
| Main branch restriction | Trusted workflow execution |
| Git SHA validation | Reject malformed image references |
| Git history verification | Confirm target commit ancestry |
| Docker manifest verification | Confirm artifact availability |
| Read-only registry token | Restrict registry permissions |
| Azure OIDC | Avoid persistent Azure credentials |
| Shared concurrency group | Prevent overlapping deployments |
| Terraform state locking | Protect infrastructure state |
| JSON plan validation | Reject unexpected resource changes |
| Saved execution plan | Apply the validated changes |
| Smoke tests | Verify application recovery |

The Python validation script limits Terraform changes to the
existing Azure Container App and the intended image and version
configuration.

Unexpected creation, destruction or infrastructure changes
are rejected.

[Rollback validation script](../scripts/validate_rollback.py)

## 6. Identify the Current Application Version

```bash
az containerapp show \
  --name ca-exam-results \
  --resource-group CAPGEMINI-INTERVIEW \
  --query '{
    Image:properties.template.containers[0].image,
    Revision:properties.latestReadyRevisionName,
    Status:properties.runningStatus
  }' \
  -o yaml
```

```bash
APP_URL=$(terraform -chdir=infrastructure output -raw app_url)

curl -fsS "$APP_URL/version" | jq
```

Review previous successful deployments.

```bash
gh run list \
  --workflow ci-cd.yml \
  --branch main \
  --status success \
  --limit 10
```

## 7. Select a Known-Good Version

The following example uses the validated exercise target.

```bash
STABLE_SHA=$(git rev-parse '8e3f514^{commit}')

STABLE_IMAGE="mcmoussi/exam-results-platform:$STABLE_SHA"

echo "$STABLE_IMAGE"
```

Verify image availability with an authenticated Docker client.

```bash
docker manifest inspect "$STABLE_IMAGE" > /dev/null
```

## 8. Execute a Dry Run

```bash
gh workflow run rollback.yml \
  --ref main \
  -f image_sha="${STABLE_SHA:?}" \
  -f reason="Validate rollback execution plan" \
  -f dry_run=true
```

```bash
gh run list --workflow rollback.yml --limit 5
```

Monitor the selected workflow execution using its run ID.

```bash
gh run watch RUN_ID --exit-status
```

Expected Terraform plan for a different target version:

```text
Plan: 0 to add, 1 to change, 0 to destroy.
```

Review the plan and validation results before proceeding.

## 9. Execute the Rollback

```bash
gh workflow run rollback.yml \
  --ref main \
  -f image_sha="${STABLE_SHA:?}" \
  -f reason="Restore previously validated application version" \
  -f dry_run=false
```

The workflow generates and validates a new Terraform plan before
applying it.

```bash
gh run list --workflow rollback.yml --limit 5

gh run watch RUN_ID --exit-status
```

Replace RUN_ID with the corresponding execution ID.

## 10. Verify Recovery

```bash
az containerapp revision list \
  --name ca-exam-results \
  --resource-group CAPGEMINI-INTERVIEW \
  --all \
  -o table
```

Verify that the new revision is healthy, active and receives
100% of application traffic.

```bash
RESTORED_SHA=$(curl -fsS "$APP_URL/version" | jq -r '.version')

test "$RESTORED_SHA" = "${STABLE_SHA:?}"
```

Verify functional endpoints.

```bash
for endpoint in \
  health/live \
  health/ready \
  version \
  api/results/100001 \
  api/results/100003 \
  api/results/100005 \
  api/results/999999 \
  api/results/abc
do
  curl -sS -o /dev/null \
    -w "$endpoint | HTTP %{http_code} | %{time_total}s\n" \
    "$APP_URL/$endpoint"
done
```

## 11. Recovery Exercise Results

A controlled application rollback was executed on December 21, 2026.

The exercise restored an existing application image without
introducing a deliberate production outage.

| Property | Before rollback | After rollback |
|---|---|---|
| Git image tag | f74e056 | 8e3f514 |
| Azure revision | 0000004 | 0000005 |
| Traffic allocation | 100% | 100% |
| Health state | Healthy | Healthy |
| Application status | Running | Running |
| Git branch | main | main |

### Execution measurements

| Metric | Result |
|---|---:|
| Dry-run workflow duration | 54 seconds |
| Rollback workflow duration | 106 seconds |
| Rollback job duration | 96 seconds |
| Manually measured elapsed time | 145 seconds |
| Post-recovery endpoint checks | 8/8 passed |

### Functional verification

| Endpoint | HTTP status | Response time |
|---|---:|---:|
| /health/live | 200 | 120.43 ms |
| /health/ready | 200 | 120.10 ms |
| /version | 200 | 124.95 ms |
| /api/results/100001 | 200 | 117.91 ms |
| /api/results/100003 | 200 | 127.41 ms |
| /api/results/100005 | 200 | 126.35 ms |
| /api/results/999999 | 404 | 116.07 ms |
| /api/results/abc | 422 | 127.07 ms |

### Execution evidence

- [Initial deployment](https://github.com/mcmoussi/exam-results-platform/actions/runs/50813286924)
- [Rollback dry run](https://github.com/mcmoussi/exam-results-platform/actions/runs/50814554521)
- [Successful rollback](https://github.com/mcmoussi/exam-results-platform/actions/runs/50814979722)
- [Rollback workflow](../.github/workflows/rollback.yml)

## 12. Recovery Assessment

The controlled exercise successfully restored the expected image
and application version.

The automated workflow completed in 106 seconds.

This measurement represents the duration of a single recovery
workflow.

Continuous availability measurements and multiple incident
samples would be required to quantify service interruption
and calculate meaningful MTTR statistics.

## 13. Failure Handling

If the rollback fails:

1. Inspect GitHub Actions execution logs.
2. Verify registry credentials and image availability.
3. Check Azure authentication and permissions.
4. Inspect Terraform state locking and configuration drift.
5. Review Container Apps revision health and system logs.
6. Investigate startup and readiness probe failures.
7. Select another known-good image if required.

Do not bypass plan validation without investigating the
unexpected infrastructure changes.

## 14. Post-Incident Actions

- Monitor application error rates and latency.
- Confirm successful business requests.
- Record the incident and recovery timeline.
- Identify the root cause.
- Prepare a corrective Pull Request.
- Document preventive actions.

The next successful deployment from main will deploy the image
associated with its new commit SHA.

During an active incident, coordinate main branch deployments
to avoid reintroducing a faulty release.

