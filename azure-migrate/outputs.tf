output "resource_group_id" {
  description = "ID of the resource group created for the Azure Migrate project"
  value       = azurerm_resource_group.this.id
}

output "resource_group_name" {
  description = "Name of the resource group created for the Azure Migrate project"
  value       = azurerm_resource_group.this.name
}

output "utility_storage_account_id" {
  description = "ID of the utility storage account"
  value       = azurerm_storage_account.utility.id
}

output "utility_storage_account_name" {
  description = "Name of the utility storage account"
  value       = azurerm_storage_account.utility.name
}

output "migrate_project_id" {
  description = "ID of the Azure Migrate project"
  value       = azapi_resource.migrate_project.id
}

output "migrate_project_name" {
  description = "Name of the Azure Migrate project"
  value       = azapi_resource.migrate_project.name
}

output "migrate_project_location" {
  description = "Location of the Azure Migrate project"
  value       = azapi_resource.migrate_project.location
}

output "migrate_project_principal_id" {
  description = "System-assigned managed identity principal ID for the Azure Migrate project"
  value       = azapi_resource.migrate_project.identity[0].principal_id
}