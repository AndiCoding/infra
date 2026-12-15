variable "environment" {
  description = "staging or prod."
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be staging or prod."
  }
}

variable "name" {
  description = "Base name used in resource names (must match the persistent stack)."
  type        = string
  default     = "andreasvaldal"
}

variable "location" {
  description = "Region for the API (Container Apps)."
  type        = string
  default     = "norwayeast"
}

variable "static_web_app_location" {
  description = "Static Web Apps is only offered in some regions; content is served from the global edge anyway."
  type        = string
  default     = "westeurope"
}

variable "api_image" {
  description = "Initial container image. The deploy pipeline (AND-6) replaces it; Terraform ignores later changes."
  type        = string
  default     = "mcr.microsoft.com/k8se/quickstart:latest"
}

variable "api_port" {
  description = "Port the API container listens on (80 for the quickstart image, 8000 for FastAPI)."
  type        = number
  default     = 80
}

variable "enable_availability_tests" {
  description = "Create Application Insights standard web tests for site and API /health (incurs ~$0.0005 per test run; keep false for 0 kr/month)."
  type        = bool
  default     = false
}

variable "api_health_path" {
  description = "HTTP path checked by the optional API availability test."
  type        = string
  default     = "/health"
}

variable "extra_cors_origins" {
  description = "Origins besides the Static Web App's default host that may call the API, e.g. the custom domain. Must match what the deploy pipeline sets, or an apply and a deploy undo each other."
  type        = list(string)
  default     = []
}
