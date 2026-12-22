#!/usr/bin/env bash
# Creates the RG + storage account that holds Terraform state.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(dirname "$SCRIPT_DIR")"
BACKEND_FILE="$TERRAFORM_DIR/backend.hcl"

LOCATION="${LOCATION:-australiaeast}"
RG_NAME="${RG_NAME:-rg-tfstate-aue}"
SA_NAME="${SA_NAME:-sttfstate${RANDOM}${RANDOM}}"   # must be globally unique
CONTAINER="${CONTAINER:-tfstate}"
SP_CLIENT_ID="${SP_CLIENT_ID:?Set SP_CLIENT_ID to your service principal app ID}"

az account show >/dev/null 2>&1 || { echo "Run 'az login' first."; exit 1; }
SUB_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

echo "Registering Microsoft.OffAzure resource provider..."
az provider register --namespace Microsoft.OffAzure --wait

echo "Registering Microsoft.Migrate resource provider..."
az provider register --namespace Microsoft.Migrate --wait

echo "Creating resource group $RG_NAME..."
az group create -n "$RG_NAME" -l "$LOCATION" -o none

echo "Creating storage account $SA_NAME..."
az storage account create -n "$SA_NAME" -g "$RG_NAME" -l "$LOCATION" \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 \
  --allow-blob-public-access false -o none

az storage account blob-service-properties update \
  --account-name "$SA_NAME" -g "$RG_NAME" --enable-versioning true -o none

echo "Creating container $CONTAINER..."
az storage container-rm create --storage-account "$SA_NAME" -n "$CONTAINER" -o none

echo "Granting the service principal blob access..."
SA_ID=$(az storage account show -n "$SA_NAME" -g "$RG_NAME" --query id -o tsv)
ROLE_ASSIGNMENT_ID=$(az role assignment list \
  --assignee "$SP_CLIENT_ID" \
  --scope "$SA_ID" \
  --query "[?roleDefinitionName=='Storage Blob Data Contributor'].id | [0]" \
  -o tsv)
if [[ -z "$ROLE_ASSIGNMENT_ID" || "$ROLE_ASSIGNMENT_ID" == "None" ]]; then
  az role assignment create --assignee "$SP_CLIENT_ID" \
    --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none
else
  echo "Blob access role assignment already exists."
fi

cat > "$BACKEND_FILE" <<EOF
resource_group_name  = "$RG_NAME"
storage_account_name = "$SA_NAME"
container_name       = "$CONTAINER"
key                  = "azure-migrate.tfstate"
use_azuread_auth     = true
subscription_id      = "$SUB_ID"
tenant_id            = "$TENANT_ID"
client_id            = "$SP_CLIENT_ID"
EOF

echo "Done. $BACKEND_FILE written. Storage account: $SA_NAME"
