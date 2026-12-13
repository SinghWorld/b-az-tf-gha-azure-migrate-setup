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
  description = "Tags applied to the resource group and utility storage account"
  default     = {}
}

variable "utility_storage_account_name" {
  type        = string
  description = "Globally unique, 3-24 chars, lowercase letters and digits only"
}
