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
