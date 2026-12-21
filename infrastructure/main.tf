locals {
  app_name         = "ca-exam-results"
  environment_name = "cae-exam-results"
  workspace_name   = "law-exam-results"
  port             = 8000

  tags = {
    project     = "exam-results-platform"
    environment = var.app_environment
    managed_by  = "terraform"
  }
}

# Centralized logging
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = local.tags
}

# Managed Container Apps environment
resource "azurerm_container_app_environment" "main" {
  name                       = local.environment_name
  location                   = var.location
  resource_group_name        = var.resource_group_name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  logs_destination           = "log-analytics"
  public_network_access      = "Enabled"

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
    minimum_count         = 0
    maximum_count         = 0
  }

  tags = local.tags
}

# Application deployment
resource "azurerm_container_app" "main" {
  name                         = local.app_name
  resource_group_name          = var.resource_group_name
  container_app_environment_id = azurerm_container_app_environment.main.id
  revision_mode                = "Single"
  max_inactive_revisions       = 10
  workload_profile_name        = "Consumption"

  tags = local.tags

  # Private Docker Hub authentication
  secret {
    name  = "dockerhub-pull-token"
    value = var.dockerhub_pull_token
  }

  # Application Insights connection string
  secret {
    name  = "appinsights-connection-string"
    value = azurerm_application_insights.main.connection_string
  }

  registry {
    server               = "docker.io"
    username             = var.dockerhub_username
    password_secret_name = "dockerhub-pull-token"
  }

  # Public HTTPS ingress
  ingress {
    external_enabled           = true
    allow_insecure_connections = false
    target_port                = local.port
    transport                  = "auto"

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas                     = 0
    max_replicas                     = 3
    cooldown_period_in_seconds       = 300
    polling_interval_in_seconds      = 30
    termination_grace_period_seconds = 30

    container {
      name   = local.app_name
      image  = var.container_image
      cpu    = 0.25
      memory = "0.5Gi"

      # Application version traceability
      env {
        name  = "APP_VERSION"
        value = split(":", var.container_image)[1]
      }

      env {
        name  = "APP_ENV"
        value = var.app_environment
      }

      # Startup health check
      env {
        name        = "APPLICATIONINSIGHTS_CONNECTION_STRING"
        secret_name = "appinsights-connection-string"
      }

      env {
        name  = "OTEL_SERVICE_NAME"
        value = "exam-results"
      }

      startup_probe {
        transport               = "HTTP"
        port                    = local.port
        path                    = "/health/live"
        initial_delay           = 1
        interval_seconds        = 2
        timeout                 = 2
        failure_count_threshold = 15
      }

      # Runtime health check
      liveness_probe {
        transport               = "HTTP"
        port                    = local.port
        path                    = "/health/live"
        initial_delay           = 5
        interval_seconds        = 15
        timeout                 = 3
        failure_count_threshold = 3
      }

      # Traffic readiness check
      readiness_probe {
        transport               = "HTTP"
        port                    = local.port
        path                    = "/health/ready"
        initial_delay           = 3
        interval_seconds        = 10
        timeout                 = 3
        failure_count_threshold = 3
        success_count_threshold = 1
      }
    }

    # HTTP concurrency-based autoscaling
    http_scale_rule {
      name                = "http-scaling-rule"
      concurrent_requests = "10"
    }
  }
}
