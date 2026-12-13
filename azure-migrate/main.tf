data "azurerm_client_config" "current" {}

import {
  to = azurerm_resource_provider_registration.migrate
  id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Migrate"
}

resource "azurerm_resource_provider_registration" "migrate" {
  name = "Microsoft.Migrate"
}

resource "azurerm_resource_group" "this" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# Utility storage for the Azure Migrate project
resource "azurerm_storage_account" "utility" {
  name                            = var.utility_storage_account_name
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azapi_resource" "migrate_project" {
  type      = "Microsoft.Migrate/migrateProjects@2020-05-01"
  name      = var.project_name
  parent_id = azurerm_resource_group.this.id
  location  = azurerm_resource_group.this.location

  body = {
    properties = {
      publicNetworkAccess     = "Enabled"
      utilityStorageAccountId = azurerm_storage_account.utility.id
    }
  }

  depends_on = [azurerm_resource_provider_registration.migrate]
}

output "project_id" {
  value = azapi_resource.migrate_project.id
}