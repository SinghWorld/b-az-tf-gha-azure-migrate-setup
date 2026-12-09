variable "subscription_id" {
  type        = string
  description = "Azure subscription ID"
}

variable "tenant_id" {
  type        = string
  description = "Entra tenant ID"
}

variable "client_id" {
  type        = string
  description = "Service principal application (client) ID"
}

variable "client_secret" {
  type        = string
  description = "Service principal secret"
  sensitive   = true
}

variable "location" {
  type        = string
  description = "Azure region for the RG and project"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group name"
}

variable "project_name" {
  type        = string
  description = "Azure Migrate project name (3-24 chars, letters/digits/hyphens)"
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to all resources"
  default     = {}
}

variable "utility_storage_account_name" {
  type        = string
  description = "Globally unique, 3-24 chars, lowercase letters and digits only"
}
