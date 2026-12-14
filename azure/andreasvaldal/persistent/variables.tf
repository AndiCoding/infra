variable "location" {
  description = "Azure region for the data stores."
  type        = string
  default     = "norwayeast"
}

variable "name" {
  description = "Base name used in resource names."
  type        = string
  default     = "andreasvaldal"
}

variable "cosmos_location" {
  description = "Region for Cosmos DB. Norway East had no Cosmos DB capacity for new accounts (Dec 2026), so it lives in the closest region."
  type        = string
  default     = "swedencentral"
}

variable "budget_contact_email" {
  description = "Comma-separated email address(es) for budget and monitoring alerts. Pass via TF_VAR_budget_contact_email so real addresses are never committed."
  type        = string
  default     = ""
}

variable "budget_amount" {
  description = "Monthly Azure cost budget threshold in subscription currency (NOK)."
  type        = number
  default     = 100
}

variable "budget_start_date" {
  description = "First-of-month RFC3339 timestamp for the recurring monthly budget."
  type        = string
  default     = "2026-12-01T00:00:00Z"
}
