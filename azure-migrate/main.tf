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
  public_network_access_enabled   = true
  network_rules {
    default_action = "Allow"
  }
  tags = var.tags
}

resource "azapi_resource" "migrate_project" {
  type      = "Microsoft.Migrate/migrateProjects@2020-05-01"
  name      = var.project_name
  parent_id = azurerm_resource_group.this.id
  location  = azurerm_resource_group.this.location

  identity {
    type = "SystemAssigned"
  }

  # The published Microsoft.Migrate schema omits the identity field exposed by
  # portal-created projects, so allow Azure to validate this resource payload.
  schema_validation_enabled = false

  body = {
    properties = {
      publicNetworkAccess     = "Enabled"
      utilityStorageAccountId = azurerm_storage_account.utility.id
    }
  }
}

resource "azurerm_role_assignment" "migrate_project_storage" {
  name                             = uuidv5("url", "${azurerm_storage_account.utility.id}/${azapi_resource.migrate_project.identity[0].principal_id}/Storage Blob Data Contributor")
  scope                            = azurerm_storage_account.utility.id
  role_definition_name             = "Storage Blob Data Contributor"
  principal_id                     = azapi_resource.migrate_project.identity[0].principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}