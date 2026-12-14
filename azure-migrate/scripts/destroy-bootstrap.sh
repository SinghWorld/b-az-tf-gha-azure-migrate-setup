#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(dirname "$SCRIPT_DIR")"
BACKEND_FILE="$TERRAFORM_DIR/backend.hcl"
DELETE_RESOURCE_GROUP=false

if [[ "${1:-}" == "--delete-resource-group" && $# -eq 1 ]]; then
  DELETE_RESOURCE_GROUP=true
elif [[ $# -ne 0 ]]; then
  echo "Usage: $0 [--delete-resource-group]" >&2
  exit 2
fi

if [[ ! -f "$BACKEND_FILE" ]]; then
  echo "Backend configuration not found: $BACKEND_FILE" >&2
  echo "Cannot identify the bootstrap resources to delete." >&2
  exit 1
fi

backend_value() {
  local key="$1"
  sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*\"([^\"]*)\"[[:space:]]*$/\1/p" \
    "$BACKEND_FILE" | head -n 1
}

RG_NAME="$(backend_value resource_group_name)"
SA_NAME="$(backend_value storage_account_name)"
SUB_ID="$(backend_value subscription_id)"
CLIENT_ID="$(backend_value client_id)"

if [[ -z "$RG_NAME" || -z "$SA_NAME" || -z "$SUB_ID" || -z "$CLIENT_ID" ]]; then
  echo "Backend configuration is missing required bootstrap values." >&2
  exit 1
fi

if ! command -v az >/dev/null 2>&1; then
  echo "Azure CLI ('az') is required." >&2
  exit 1
fi

CURRENT_SUB_ID="$(az account show --query id -o tsv)"
if [[ "$CURRENT_SUB_ID" != "$SUB_ID" ]]; then
  echo "The selected Azure subscription does not match backend.hcl." >&2
  echo "Expected: $SUB_ID" >&2
  echo "Selected: $CURRENT_SUB_ID" >&2
  exit 1
fi

SA_ID="$(az storage account show --name "$SA_NAME" --resource-group "$RG_NAME" --query id -o tsv)"
if [[ -z "$SA_ID" ]]; then
  echo "Could not find storage account '$SA_NAME' in resource group '$RG_NAME'." >&2
  exit 1
fi

if [[ "$DELETE_RESOURCE_GROUP" == true ]]; then
  RESOURCE_IDS="$(az resource list --resource-group "$RG_NAME" --query '[].id' -o tsv)"
  while IFS= read -r resource_id; do
    [[ -z "$resource_id" || "$resource_id" == "$SA_ID" ]] && continue
    echo "Refusing to delete resource group '$RG_NAME'; it contains another resource:" >&2
    echo "  $resource_id" >&2
    exit 1
  done <<< "$RESOURCE_IDS"
  echo "This will delete the Terraform state storage account and the entire resource group '$RG_NAME'."
  echo "The resource group contains no resources other than '$SA_NAME'."
  CONFIRM_TEXT="DELETE $RG_NAME"
else
  echo "This will delete storage account '$SA_NAME', including its Terraform state and container."
  echo "The resource group '$RG_NAME' will be left in place."
  CONFIRM_TEXT="DELETE $SA_NAME"
fi

echo "Do not continue if you still need the Terraform state or backend."
read -r -p "Type '$CONFIRM_TEXT' to continue: " CONFIRMATION
if [[ "$CONFIRMATION" != "$CONFIRM_TEXT" ]]; then
  echo "Confirmation did not match; nothing was deleted." >&2
  exit 1
fi

ROLE_ASSIGNMENT_ID="$(az role assignment list \
  --assignee "$CLIENT_ID" \
  --scope "$SA_ID" \
  --query "[?roleDefinitionName=='Storage Blob Data Contributor'].id | [0]" \
  -o tsv)"
if [[ -n "$ROLE_ASSIGNMENT_ID" && "$ROLE_ASSIGNMENT_ID" != "None" ]]; then
  echo "Removing the bootstrap role assignment..."
  az role assignment delete --ids "$ROLE_ASSIGNMENT_ID" -o none
fi

if [[ "$DELETE_RESOURCE_GROUP" == true ]]; then
  echo "Deleting resource group '$RG_NAME'..."
  az group delete --name "$RG_NAME" --yes
else
  echo "Deleting storage account '$SA_NAME'..."
  az storage account delete --name "$SA_NAME" --resource-group "$RG_NAME" --yes
fi

echo "Bootstrap resources deleted."
