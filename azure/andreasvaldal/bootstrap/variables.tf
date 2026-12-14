variable "location" {
  description = "Azure region for the state storage."
  type        = string
  default     = "norwayeast"
}

variable "state_storage_account_name" {
  description = "Globally unique name of the storage account that holds Terraform state."
  type        = string
  default     = "standreasvaldaltfstate"
}
