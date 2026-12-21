# Exam Results Platform

A containerized examination results portal deployed on Microsoft Azure,
with automated infrastructure provisioning, continuous delivery,
observability, performance testing and controlled application recovery.

The project demonstrates the implementation of DevOps and Site Reliability
Engineering practices around a lightweight web application.

## 1. Live Application

[Open Exam Results Platform](https://ca-exam-results.purplesand-dc4db4fc.westeurope.azurecontainerapps.io)

The demonstration environment uses fictional examination results.

| Candidate ID | Expected result |
|---|---|
| 100001 | Emma Martin - Passed |
| 100002 | Lucas Bernard - Passed |
| 100003 | Sarah Wilson - Failed |
| 100004 | Adam Smith - Passed |
| 100005 | Sophia Davis - Passed |
| 999999 | Candidate not found |

The application supports horizontal autoscaling and scale-to-zero.
The first request after an idle period may experience additional latency.

## 2. Architecture

```mermaid
flowchart TB
    User["End User"]
    Developer["Developer"]

    subgraph GitHub["Source Control and Automation"]
        Repo["GitHub Repository"]
        CI["GitHub Actions"]
        Quality["Ruff / Pytest / Coverage"]
        Build["Docker Build and Runtime Tests"]
        Scan["Trivy Security Scan"]
        Terraform["Terraform Plan and Apply"]
        Smoke["Post-deployment Smoke Tests"]
        Rollback["Manual Rollback Workflow"]
    end

    Registry["Private Docker Hub Registry"]

    subgraph Azure["Microsoft Azure - West Europe"]
        Identity["Managed Identity / OIDC"]
        State["Azure Blob Storage - Terraform State"]

        subgraph ACA["Azure Container Apps Environment"]
            Ingress["Public HTTPS Ingress"]
            App["FastAPI and Static Frontend"]
            Scaling["HTTP Autoscaling 0-3 Replicas"]
        end

        Insights["Application Insights"]
        Logs["Log Analytics Workspace"]
        Monitor["Azure Monitor Alert Rules"]
        Dashboard["SRE Workbook"]
        Action["Action Group"]
    end

    Email["Operations Email"]

    Developer --> Repo
    Repo --> CI
    CI --> Quality
    Quality --> Build
    Build --> Scan
    Scan --> Registry
    Scan --> Terraform
    CI --> Identity
    Identity --> Terraform
    Terraform --> State
    Terraform --> ACA
    Terraform --> Insights
    Terraform --> Monitor
    Terraform --> Dashboard
    Registry --> App
    User --> Ingress
    Ingress --> App
    Scaling --> App
    Terraform --> Smoke
    Smoke --> Ingress
    Rollback --> Terraform
    App --> Insights
    Insights --> Logs
    Logs --> Monitor
    Logs --> Dashboard
    Monitor --> Action
    Action --> Email
```

The application is packaged as a single container containing the FastAPI
backend and the static frontend.

Application instances are stateless and can be created or removed
according to incoming traffic.

Infrastructure provisioning and application deployment are managed
through Terraform and GitHub Actions.

## 3. Technology Stack and Architecture Decisions

| Technology | Purpose | Selection rationale |
|---|---|---|
| Python 3.12 | Application development | Readability and mature ecosystem |
| FastAPI | REST API | Input validation and automatic API documentation |
| HTML/CSS/JavaScript | Frontend | Lightweight implementation with minimal dependencies |
| Uvicorn | ASGI server | Native integration with FastAPI |
| Docker | Containerization | Reproducible runtime environment |
| Docker Hub | Private image registry | Simple integration and versioned application artifacts |
| GitHub Actions | CI/CD | Native repository integration and OIDC support |
| Terraform | Infrastructure as Code | Reproducibility, planning and state management |
| Azure Container Apps | Application hosting | Managed container execution and automatic scaling |
| Azure Blob Storage | Terraform backend | Remote state persistence and locking |
| OpenTelemetry | Instrumentation | Standardized telemetry collection |
| Application Insights | Application monitoring | Request tracing and performance analysis |
| Log Analytics | Centralized telemetry | KQL-based investigation |
| Azure Monitor | Alerting | Automated incident detection and notification |
| Azure Workbooks | Visualization | Centralized operational dashboard |
| Ruff | Code quality | Fast linting and consistent formatting |
| Pytest | Automated testing | Functional and regression testing |
| Trivy | Vulnerability scanning | Container image security validation |
| Grafana k6 | Performance testing | Reproducible load scenarios and thresholds |

### Architecture Trade-offs

#### Azure Container Apps

Azure Container Apps provides managed ingress, HTTPS, revision
management, autoscaling and container orchestration.

For this workload, it reduces operational complexity compared
with managing a dedicated Kubernetes cluster.

AKS would become relevant for more advanced orchestration,
networking or workload isolation requirements.

#### Single-container application

The frontend and backend share the same application container.

This simplifies deployment, version management and rollback while
avoiding cross-origin configuration between separate services.

Independent frontend hosting could be introduced if both components
require different scaling or release strategies.

#### Data storage

The application uses a small, read-only dataset embedded in the
application package.

All replicas therefore expose the same examination results without
requiring an external database.

A real examination platform would require persistent storage,
authentication, authorization and appropriate personal data protection.

#### Private container registry

Docker Hub provides a private registry with separate credentials
for image publication and image consumption.

Azure Container Registry would be an alternative for deeper Azure
integration and managed identity-based image pulls.

## 4. Repository Structure

```text
.
├── app/
│   ├── main.py
│   ├── results.py
│   ├── telemetry.py
│   ├── requirements.in
│   ├── requirements.txt
│   └── static/
│       ├── index.html
│       ├── style.css
│       └── app.js
├── tests/
│   ├── test_main.py
│   └── test_telemetry.py
├── infrastructure/
│   ├── backend.tf
│   ├── versions.tf
│   ├── providers.tf
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── monitoring.tf
│   ├── alerting.tf
│   └── dashboard.tf
├── .github/workflows/
│   ├── ci-cd.yml
│   ├── rollback.yml
│   └── test-auth.yml
├── scripts/
│   └── validate_rollback.py
├── load-tests/
│   └── load-test.js
├── docs/
│   ├── performance.md
│   ├── monitoring.md
│   ├── rollback.md
│   ├── autoscaling.txt
│   ├── cold-start.txt
│   └── load-test-results.txt
├── Dockerfile
├── .dockerignore
├── .gitignore
├── requirements-dev.in
├── requirements-dev.txt
└── README.md
```

## 5. Local Installation

### Prerequisites

- Git
- Python 3.12
- uv
- Docker Engine
- curl

Additional tools for infrastructure management and performance testing:

- Terraform 1.17.3
- Azure CLI
- GitHub CLI
- jq
- Grafana k6

### Clone the repository

```bash
git clone https://github.com/mcmoussi/exam-results-platform.git

cd exam-results-platform
```

Repository access is required while the repository remains private.

### Create the Python environment

```bash
uv venv --python 3.12

source .venv/bin/activate

uv pip install -r requirements-dev.txt
```

### Start the application

```bash
APP_ENV=local APP_VERSION=dev \
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Open the following URLs:

- [Application](http://127.0.0.1:8000)
- [Swagger UI](http://127.0.0.1:8000/docs)
- [Readiness endpoint](http://127.0.0.1:8000/health/ready)

Azure telemetry is optional during local development.

### Run with Docker

```bash
docker build -t exam-results-platform:local .

docker run --rm \
  --name exam-results-local \
  --cpus="0.25" \
  --memory="512m" \
  -p 127.0.0.1:8080:8000 \
  -e APP_VERSION=local \
  -e APP_ENV=local \
  exam-results-platform:local
```

The containerized application is available at:

http://127.0.0.1:8080

## 6. API Endpoints

| Method | Endpoint | Purpose | Expected status |
|---|---|---|---|
| GET | / | Student portal | 200 |
| GET | /health/live | Liveness probe | 200 |
| GET | /health/ready | Readiness probe | 200 / 503 |
| GET | /version | Deployment identification | 200 |
| GET | /api/results/100001 | Existing candidate | 200 |
| GET | /api/results/999999 | Unknown candidate | 404 |
| GET | /api/results/abc | Invalid candidate identifier | 422 |
| GET | /docs | Interactive API documentation | 200 |

### Example request

```bash
curl -fsS http://127.0.0.1:8000/api/results/100001
```

### Example response

```json
{
  "candidate_id": "100001",
  "name": "Emma Martin",
  "exam": "Computer Science",
  "score": 17.5,
  "status": "Passed"
}
```

## 7. Automated CI/CD Pipeline

The delivery pipeline is implemented using GitHub Actions.

[CI/CD workflow](.github/workflows/ci-cd.yml)

```mermaid
flowchart TD
    Git["Push or Pull Request"]
    Git --> Quality["Ruff and Pytest"]
    Git --> TF["Terraform Format and Validate"]
    Quality --> Build["Docker Build"]
    TF --> Build
    Build --> Runtime["Container Runtime Tests"]
    Runtime --> Security["Trivy Vulnerability Scan"]
    Security --> Decision{"Trusted main deployment?"}
    Decision -->|No| PR["Pull Request Checks Complete"]
    Decision -->|Yes| Push["Publish SHA-tagged Image"]
    Push --> OIDC["Azure OIDC Authentication"]
    OIDC --> Plan["Terraform Plan"]
    Plan --> Guard["Destructive Change Protection"]
    Guard --> Apply["Terraform Apply"]
    Apply --> Smoke["External Smoke Tests"]
    Smoke --> Success["Deployment Verified"]
```

### Pull Request validation

Pull Requests execute the following checks before merging:

- Terraform formatting and configuration validation.
- Python linting and formatting.
- Automated tests with coverage enforcement.
- Docker image construction.
- Container readiness and functional validation.
- Non-root execution verification.
- Container vulnerability scanning.

Azure deployment and post-deployment smoke tests are skipped
for Pull Requests.

### Main branch deployment

Successful validation on main triggers:

1. Publication of the Docker image using the Git commit SHA.
2. Azure authentication through workload identity federation.
3. Terraform remote backend initialization.
4. Terraform execution plan generation.
5. Validation against destructive infrastructure changes.
6. Application and infrastructure deployment.
7. Public HTTPS smoke tests.
8. Deployment summary generation.

The workflow uses concurrency controls to serialize production
deployments and rollback operations.

## 8. Testing Strategy

### Code quality

```bash
ruff check app/ tests/

ruff format --check app/ tests/
```

### Automated tests

```bash
python -m pytest \
  --cov=app \
  --cov-report=term-missing \
  --cov-fail-under=80 \
  -v
```

The pipeline requires at least 80% application code coverage.

### Container testing

Before publication, the CI workflow starts the container and checks
application readiness, functional responses, version information
and non-root execution.

### Security scanning

Trivy scans the application image for HIGH and CRITICAL
vulnerabilities with available fixes.

The configured security gate fails when matching vulnerabilities
are detected.

Unfixed vulnerabilities require separate risk assessment.

### Post-deployment smoke tests

External smoke tests validate the deployed public application.

Checks include:

- HTTPS endpoint accessibility.
- Application readiness and liveness.
- Deployed Git SHA.
- Frontend and static assets.
- Candidate result correctness.
- Expected HTTP 404 and 422 responses.

These checks complement internal container health probes.

## 9. Infrastructure as Code

Terraform manages the application infrastructure through the AzureRM
provider.

| Resource | Purpose |
|---|---|
| Azure Container Apps Environment | Managed container hosting |
| Azure Container App | Application execution |
| Log Analytics Workspace | Centralized logs |
| Application Insights | Application telemetry |
| Action Group | Email notification delivery |
| Scheduled Query Alert | HTTP 5xx detection |
| Azure Workbook | SRE dashboard |

### Bootstrap resources

The following resources are provisioned separately before the
application deployment:

- Existing Azure resource group.
- User-assigned managed identity.
- GitHub OIDC federated credential.
- Terraform backend storage account.
- Private Terraform state container.
- Required Azure RBAC assignments.

Separating bootstrap resources allows the remote backend and
deployment identity to remain available throughout application
infrastructure lifecycle operations.

### Terraform backend

The Azure Blob Storage backend uses:

- Microsoft Entra ID authentication.
- HTTPS-only access.
- Minimum TLS 1.2.
- Disabled anonymous blob access.
- Disabled shared key authentication.
- Blob versioning.
- Seven-day blob soft delete.
- Remote state locking.

Terraform state can contain sensitive resource attributes.
Access is restricted through Azure RBAC.

### Reproducing the cloud deployment

For deployment in another Azure environment:

1. Create or select an authorized resource group.
2. Register the required Azure resource providers.
3. Provision a private storage account and state container.
4. Update the backend configuration in infrastructure/backend.tf.
5. Create a user-assigned managed identity.
6. Configure a GitHub OIDC federated credential restricted to main.
7. Grant Contributor at the application resource group scope.
8. Grant Storage Blob Data Contributor at the state container scope.
9. Create a private Docker Hub repository.
10. Adapt the image validation expression and project-specific
    resource names when using another registry or repository.
11. Configure GitHub Actions variables and secrets.
12. Execute the authentication validation workflow.
13. Run the CI/CD workflow from main.

The existing backend configuration references the original
demonstration environment and must be adapted before initializing
Terraform against another subscription.

### GitHub Actions variables

| Variable | Purpose |
|---|---|
| AZURE_CLIENT_ID | Managed identity client ID |
| AZURE_TENANT_ID | Microsoft Entra tenant |
| AZURE_SUBSCRIPTION_ID | Target subscription |
| AZURE_RESOURCE_GROUP | Target resource group |
| AZURE_CONTAINER_APP | Application resource name |
| AZURE_CONTAINER_ENV | Container environment name |
| DOCKERHUB_USERNAME | Registry username |
| DOCKER_IMAGE_NAME | Docker repository name |

### GitHub Actions secrets

| Secret | Purpose |
|---|---|
| DOCKERHUB_TOKEN | Publish Docker images |
| DOCKERHUB_PULL_TOKEN | Read-only image consumption |
| ALERT_EMAIL | Operations notification address |

No long-lived Azure client secret is required by the deployment
workflow.

### Local Terraform validation

From a clean checkout, configuration validation can be performed
without connecting to the remote state.

```bash
terraform -chdir=infrastructure fmt -check -recursive

terraform -chdir=infrastructure init \
  -backend=false \
  -lockfile=readonly

terraform -chdir=infrastructure validate
```

## 10. Availability and Autoscaling

| Parameter | Configuration |
|---|---|
| Hosting model | Azure Container Apps |
| Region | West Europe |
| Revision mode | Single |
| External ingress | HTTPS |
| Container port | 8000 |
| CPU per replica | 0.25 vCPU |
| Memory per replica | 0.5 GiB |
| Minimum replicas | 0 |
| Maximum replicas | 3 |
| HTTP concurrency target | 10 |
| Scaling cooldown | 300 seconds |
| Polling interval | 30 seconds |

### Health probes

| Probe | Endpoint | Period | Failure threshold |
|---|---|---:|---:|
| Startup | /health/live | 2 seconds | 15 |
| Liveness | /health/live | 15 seconds | 3 |
| Readiness | /health/ready | 10 seconds | 3 |

The startup probe allows application initialization before normal
health monitoring.

The liveness probe detects unhealthy application processes.

The readiness probe determines whether the application can serve
requests and checks the availability of the results dataset.

### Cost and availability trade-off

Scale-to-zero reduces idle compute consumption.

For workloads requiring predictable first-request latency,
a minimum replica count of one or more should be considered.

During examination result publication periods, scheduled capacity
planning and higher minimum replica counts would reduce cold-start risk.

## 11. Observability

The application integrates OpenTelemetry, Application Insights,
Log Analytics and Azure Monitor.

The monitoring implementation includes:

- Structured JSON application logs.
- Request identifiers.
- Distributed tracing identifiers.
- Application version tracking.
- HTTP response status monitoring.
- Request duration measurements.
- KQL-based incident investigation.
- HTTP 5xx alerting and email notifications.
- Terraform-managed Azure Monitor Workbook.

### Operational dashboard

The Exam Results SRE Dashboard provides seven panels covering
traffic, latency, HTTP errors, application versions and incident
investigation.

Infrastructure saturation can be investigated separately through
Azure Container Apps platform metrics.

[Monitoring and incident detection documentation](docs/monitoring.md)

## 12. Performance and Scalability Results

A controlled k6 load test was executed against the public HTTPS
endpoint on December 21, 2026.

| Metric | Observed result |
|---|---:|
| Maximum virtual users | 100 |
| HTTP requests | 18,927 |
| Functional checks | 75,708 |
| Successful checks | 100% |
| HTTP failure rate | 0% |
| Average throughput | 57.21 requests/s |
| Average response time | 19.56 ms |
| P95 response time | 22.88 ms |
| P99 response time | 44.17 ms |
| Maximum response time | 288.91 ms |
| Observed scale-out | 1 to 3 replicas |
| Observed scale-in | 3 to 1 replica |

All configured k6 thresholds passed.

These results describe the tested workload and environment.
They do not establish the maximum capacity of the application.

### Reproduce the load test

The target environment must be authorized for load testing.

```bash
export APP_URL=$(terraform -chdir=infrastructure output -raw app_url)

k6 run \
  -e BASE_URL="$APP_URL" \
  load-tests/load-test.js
```

Supporting evidence:

- [Performance analysis](docs/performance.md)
- [k6 test scenario](load-tests/load-test.js)
- [Raw load test results](docs/load-test-results.txt)
- [Autoscaling observations](docs/autoscaling.txt)
- [Sequential request measurements](docs/cold-start.txt)

## 13. Incident Detection and Recovery

Two independent operational exercises were performed.

| Exercise | Result |
|---|---|
| Synthetic HTTP 5xx detection | Successfully triggered |
| Azure Monitor severity | Sev2 |
| Observed detection time | Approximately 62 seconds |
| Email notification | Received |
| Terraform rollback dry run | Successful |
| Automated rollback workflow | Successful |
| Rollback workflow duration | 106 seconds |
| Post-rollback endpoint checks | 8/8 passed |

The monitoring exercise used controlled synthetic telemetry from
a local FastAPI instance connected to the demonstration monitoring
environment.

The recovery exercise restored a previously deployed container image.

The exercises validate separate detection and recovery capabilities.
Additional incident samples are required to establish statistically
meaningful MTTD and MTTR indicators.

[Application rollback runbook](docs/rollback.md)

## 14. Security Considerations

Implemented controls include:

- Non-root container execution.
- Multi-stage Docker build.
- Pinned Python dependencies.
- Terraform provider version locking.
- Private container registry.
- Separate registry publication and consumption credentials.
- Azure workload identity federation.
- Resource group-scoped deployment permissions.
- Restricted Terraform state access.
- HTTPS-only application ingress.
- Automated vulnerability scanning.
- Secrets managed through GitHub Actions and Container Apps.
- Terraform plan validation before deployment.

The demonstration dataset contains fictional information.

A real examination results platform would require strong user
authentication, candidate-level authorization, privacy controls
and appropriate data retention policies.

## 15. Limitations and Future Improvements

| Area | Potential improvement |
|---|---|
| Availability | Multiple minimum replicas and zone redundancy |
| External monitoring | Continuous synthetic availability tests |
| Deployment | Canary releases and progressive traffic shifting |
| Recovery | Automated rollback based on validated health indicators |
| Security | Entra ID authentication and candidate authorization |
| Container registry | Managed identity-based image pulls using ACR |
| Supply chain | Image signing, SBOM generation and digest pinning |
| Data | Managed database and backup strategy |
| Networking | WAF, private endpoints and rate limiting |
| Observability | Infrastructure saturation panels and SLO dashboards |
| Reliability | Error budgets and burn-rate alerting |
| Performance | Spike, stress and endurance testing |
| Governance | Protected branches and production approvals |
| Cost | Budget alerts and telemetry ingestion controls |
| Disaster recovery | Multi-region recovery strategy |

## 16. Resource Cleanup

Cloud resources may generate costs while provisioned.

Application resources can be reviewed using:

```bash
terraform -chdir=infrastructure state list

terraform -chdir=infrastructure plan -destroy
```

Destruction requires the appropriate authentication and Terraform
input variables.

Review the destruction plan and preserve required evidence before
performing an authorized teardown.

Bootstrap resources are managed separately and require their own
lifecycle management.

## 17. Additional Documentation

| Document | Description |
|---|---|
| [Performance Report](docs/performance.md) | Load testing methodology and results |
| [Monitoring Runbook](docs/monitoring.md) | Observability and incident investigation |
| [Rollback Runbook](docs/rollback.md) | Controlled application recovery |
| [CI/CD Pipeline](.github/workflows/ci-cd.yml) | Build, validation and deployment automation |
| [Rollback Workflow](.github/workflows/rollback.yml) | Manual recovery automation |
| [Terraform Infrastructure](infrastructure/) | Azure resource definitions |
| [Rollback Safety Controls](scripts/validate_rollback.py) | Terraform plan validation |

