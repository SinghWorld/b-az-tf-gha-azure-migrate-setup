# Azure Migrate for VMware

Provision an Azure Migrate project and its supporting resources with Terraform. This prepares the Azure side for VMware discovery; it does **not** migrate workloads.

<p align="center">
  <img alt="Microsoft Azure" src="https://img.shields.io/badge/Microsoft%20Azure-0078D4?logo=microsoftazure&logoColor=white">
  <img alt="Terraform" src="https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white">
  <img alt="GitHub" src="https://img.shields.io/badge/GitHub-181717?logo=github&logoColor=white">
  <img alt="AWS icon — not used by this project" src="https://img.shields.io/badge/AWS-not%20used%20here-232F3E?logo=amazonaws&logoColor=white">
</p>

> The AWS badge is included as a platform icon only. This configuration provisions Azure resources; it does not use AWS.

## What this provisions

**Bootstrap** (`scripts/bootstrap.sh`):

- A resource group and storage account for Terraform state
- A blob container with storage versioning enabled
- `Storage Blob Data Contributor` access for the Terraform service principal
- A local `backend.hcl` file for Terraform to connect to the state backend

**Terraform**:

- The `Microsoft.Migrate` resource provider registration
- A resource group for the Azure Migrate project
- A utility storage account for the project
- An Azure Migrate project

```mermaid
flowchart LR
    Bootstrap["Azure CLI + bootstrap.sh"] --> State["Terraform state storage"]
    Terraform["Terraform + Azure providers"] --> State
    Terraform --> Project["Azure subscription<br/>Resource group + utility storage<br/>Azure Migrate project"]
```

## Requirements

- Azure CLI and Bash (Git Bash, WSL, or another Bash environment)
- Terraform **1.6 or newer**
- An Azure subscription
- A service principal for Terraform with **Contributor** access to the subscription
- The identity used to run the bootstrap script must be able to create the state resources and assign roles. Typically, this requires **Owner**, or **Contributor** plus **User Access Administrator**, on the relevant scope.

## Setup

Run the commands below in the same Bash session so the exported variables are available to each command.

### 1. Set credentials and select the subscription

Use your service principal credentials, keeping the secret private:

```bash
export ARM_CLIENT_ID="<service-principal-application-client-id>"
export ARM_CLIENT_SECRET="<service-principal-secret>"
export ARM_TENANT_ID="<tenant-id>"
export ARM_SUBSCRIPTION_ID="<subscription-id>"

# The bootstrap script requires this name for the service principal to grant access to.
export SP_CLIENT_ID="$ARM_CLIENT_ID"

# Terraform's Azure providers read this variable for the service principal secret.
export TF_VAR_client_secret="$ARM_CLIENT_SECRET"
```

The `ARM_*` variables do not sign in the Azure CLI. Sign in and select the subscription explicitly. The account used here runs the bootstrap operations and must have the permissions listed above.

```bash
az login --service-principal \
  --username "$ARM_CLIENT_ID" \
  --password "$ARM_CLIENT_SECRET" \
  --tenant "$ARM_TENANT_ID"

az account set --subscription "$ARM_SUBSCRIPTION_ID"
```

If you use a separate administrative identity for bootstrap, sign in with that identity instead. Keep `SP_CLIENT_ID` set to the Terraform service principal's application (client) ID.

### 2. Configure Terraform

From the repository root, enter the Terraform directory and create a local variables file if you do not already have one:

```bash
cd azure-migrate
if [ ! -f terraform.tfvars ]; then
  cp terraform.tfvars.example terraform.tfvars
fi
```

Edit `terraform.tfvars` with the subscription, tenant, client ID, location, resource group, project name, utility storage account name, and tags for your deployment. The subscription and tenant should match the Azure account you selected above.

For the client secret, remove the example `client_secret = "replace-me"` line from your local `terraform.tfvars`; the exported `TF_VAR_client_secret` supplies it. Alternatively, set the real secret in that ignored local file. Never commit or share the secret.

The utility storage account name must be globally unique and contain only lowercase letters and digits.

### 3. Create the Terraform state backend

Run the bootstrap script from inside `azure-migrate`. It writes `backend.hcl` to the current directory:

```bash
bash scripts/bootstrap.sh
```

The script uses the currently selected Azure CLI subscription. It also requires `SP_CLIENT_ID`; if it is missing, set it with:

```bash
export SP_CLIENT_ID="$ARM_CLIENT_ID"
```

Optional bootstrap settings can be supplied as environment variables: `LOCATION` (default `australiaeast`), `RG_NAME` (default `rg-tfstate-aue`), `SA_NAME` (generated if omitted), and `CONTAINER` (default `tfstate`). The storage account name must be globally unique.

### 4. Initialize, review, and apply

Still in `azure-migrate`, initialize Terraform with the generated backend configuration:

```bash
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

Review the plan before confirming `terraform apply`.

## After deployment

1. Open the Azure Migrate project in the Azure portal.
2. Under **Servers**, select **Discover** and add the Discovery and Assessment tool.
3. Generate the project key and deploy the Azure Migrate appliance OVA in vCenter.
4. Allow discovery to run before creating performance-based assessments.

Appliance registration and workload migration are separate steps and are not automated by this Terraform configuration.

## Clean up

From `azure-migrate`, destroy the project resources:

```bash
terraform destroy
```

If you no longer need the Terraform state, delete its resource group **only after** you have finished using the state:

```bash
az group delete --name rg-tfstate-aue
```

If you set a custom `RG_NAME` during bootstrap, use that name instead.

## Security notes

- `terraform.tfvars`, `backend.hcl`, Terraform state, and credentials are local sensitive files. Keep them out of source control and do not share them.
- `terraform.tfvars` and `backend.hcl` are ignored by the repository's `.gitignore`.
- The Azure Migrate project's geography cannot be changed after creation.
