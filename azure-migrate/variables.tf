variable "location" {
  type        = string
  description = "Azure region for the RG and project"
  validation {
    condition     = length(var.location) > 0
    error_message = "Location must not be empty."
  }
}

variable "resource_group_name" {
  type        = string
  description = "Resource group name"
  validation {
    condition     = can(regex("^[-\\w._()]{1,90}$", var.resource_group_name))
    error_message = "Resource group name must be 1-90 characters, alphanumeric, underscores, hyphens, periods, or parentheses."
  }
}

variable "project_name" {
  type        = string
  description = "Azure Migrate project name (3-24 chars, letters/digits/hyphens)"
  validation {
    condition     = can(regex("^[a-zA-Z0-9-]{3,24}$", var.project_name))
    error_message = "Project name must be 3-24 characters, letters, digits, and hyphens only."
  }
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the resource group and utility storage account"
  default     = {}
}

variable "utility_storage_account_name" {
  type        = string
  description = "Globally unique, 3-24 chars, lowercase letters and digits only"
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.utility_storage_account_name))
    error_message = "Storage account name must be 3-24 characters, lowercase letters and digits only."
  }
}