variable "resource_group_name" {
  description = "Existing Azure resource group"
  type        = string
  default     = "CAPGEMINI-INTERVIEW"
}

variable "location" {
  description = "Azure deployment region"
  type        = string
  default     = "westeurope"
}

variable "container_image" {
  description = "Docker Hub image tagged with the full Git SHA"
  type        = string

  validation {
    condition     = can(regex("^mcmoussi/exam-results-platform:[0-9a-f]{40}$", var.container_image))
    error_message = "Use an image tagged with a full 40-character Git SHA."
  }
}

variable "dockerhub_username" {
  description = "Docker Hub registry username"
  type        = string
  default     = "mcmoussi"
}

variable "dockerhub_pull_token" {
  description = "Read-only Docker Hub access token"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.dockerhub_pull_token) > 0
    error_message = "Docker Hub pull token cannot be empty."
  }
}

variable "app_environment" {
  description = "Application deployment environment"
  type        = string
  default     = "production"
}
