# Azure Migrate for VMware

Provision an Azure Migrate project and its supporting resources with Terraform. This prepares the Azure side for VMware discovery; it does **not** migrate workloads.

<p align="center">
  <img alt="Microsoft Azure" src="https://img.shields.io/badge/Microsoft%20Azure-0078D4?logo=microsoftazure&logoColor=white">
  <img alt="Terraform" src="https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white">
  <img alt="GitHub" src="https://img.shields.io/badge/GitHub-181717?logo=github&logoColor=white">
  <img alt="AWS icon — not used by this project" src="https://img.shields.io/badge/AWS-not%20used%20here-232F3E?logo=amazonaws&logoColor=white">
</p>

> The AWS badge is included as a platform icon only. This configuration provisions Azure resources; it does not use AWS.


## Project Structure

```sh
/home/dc-ops/b-az-tf-gha-azure-migrate-setup/
├── README.md                      # Comprehensive documentation
├── azure-migrate/
│   ├── main.tf                    # Azure resources (RG, storage, Migrate project)
│   ├── variables.tf               # Input variables
│   ├── provider.tf                # Terraform config + providers
│   ├── terraform.tfvars           # Local values (gitignored)
│   ├── terraform.tfvars.example   # Template for tfvars
│   ├── backend.hcl                # Remote state config (gitignored)
│   ├── .gitignore                 # Ignores sensitive files
│   ├── .terraform.lock.hcl        # Provider lock file
│   └── scripts/
│       ├── bootstrap.sh           # Registers Azure Migrate providers + creates state backend
│       └── destroy-bootstrap.sh   # Cleans up bootstrap resources
```

## What this provisions

**Bootstrap** (`scripts/bootstrap.sh`):

- A resource group and storage account for Terraform state
- A blob container with storage versioning enabled
- `Storage Blob Data Contributor` access for the Terraform service principal
- A local `backend.hcl` file for Terraform to connect to the state backend

**Terraform**:

- A resource group for the Azure Migrate project
- A utility storage account for the project artifact store
- An Azure Migrate project with a system-assigned managed identity
- `Storage Blob Data Contributor` access for the project identity on its utility storage account

The bootstrap script registers the `Microsoft.OffAzure` and `Microsoft.Migrate` resource providers with Azure CLI before creating the state backend. This avoids waiting for first-time registration during Azure Migrate discovery setup. Terraform does not try to create or import these subscription-level registrations.

The project identity and storage role assignment are separate from the service principal used by Terraform. The storage account has its public endpoint enabled and uses Azure's default network access (all networks); blob public/anonymous access remains disabled. Add network restrictions only after confirming the Azure Migrate service can reach it through the chosen network configuration.

The published Microsoft.Migrate API schema does not describe the identity field shown for portal-created projects. Schema validation is therefore disabled only on the project resource so Azure can validate that field at apply time. Confirm that apply reports a project principal ID and that the storage role assignment succeeds; Terraform validation alone cannot verify Azure accepts this undocumented field.

```mermaid
flowchart LR
    Bootstrap["Azure CLI + bootstrap.sh"] --> State["Terraform state storage"]
    Terraform["Terraform + Azure providers"] --> State
    Terraform --> Project["Azure subscription<br/>Resource group + utility storage<br/>Azure Migrate project"]
```

## Requirements

- Azure CLI and Bash (Git Bash, WSL, or another Bash environment)
- Terraform **1.15 or newer**
- An Azure subscription
- A service principal for Terraform with **Contributor** access to create resources and **User Access Administrator** (or **Owner**) on the utility storage account scope to grant the project identity its blob role
- The Azure CLI identity must be allowed to register resource providers, create the state backend resources, and assign roles. Typically, this requires **Owner**, or **Contributor** plus **User Access Administrator**, on the relevant scope.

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

Edit `terraform.tfvars` with the location, resource group, project name, utility storage account name, and tags for your deployment. Tags apply to the resource group and utility storage account; the Azure Migrate project API used here does not accept tags. If you already created this file using an earlier version, remove its `subscription_id`, `tenant_id`, `client_id`, and `client_secret` entries; credentials now come from the exported `ARM_*` variables.

`backend.hcl` and `terraform.tfvars` serve different purposes: `backend.hcl` tells Terraform where and how to store state; `terraform.tfvars` supplies settings for the Azure resources Terraform creates. Provider credentials come from the exported `ARM_*` environment variables, not from either file.

The utility storage account name must be globally unique and contain only lowercase letters and digits.

### 3. Create the Terraform state backend

Run the bootstrap script from the repository root or from inside `azure-migrate`. It registers `Microsoft.OffAzure` and `Microsoft.Migrate` (safe to repeat), creates the state backend, and writes the backend configuration to `azure-migrate/backend.hcl`:

```bash
# From the repository root:
bash azure-migrate/scripts/bootstrap.sh

# Or, from inside azure-migrate:
bash scripts/bootstrap.sh
```

The script uses the currently selected Azure CLI subscription. It also requires `SP_CLIENT_ID`; if it is missing, set it with:

```bash
export SP_CLIENT_ID="$ARM_CLIENT_ID"
```

Optional bootstrap settings can be supplied as environment variables: `LOCATION` (default `australiaeast`), `RG_NAME` (default `rg-tfstate-aue`), `SA_NAME` (generated if omitted), and `CONTAINER` (default `tfstate`). The storage account name must be globally unique.

### 4. Initialize, review, and apply

From inside `azure-migrate`, initialize Terraform with the generated backend configuration:

```bash
terraform init -reconfigure -backend-config=backend.hcl
terraform plan
terraform apply
```

For a fresh setup or when intentionally switching to this backend without migrating old state, pass **both** `-reconfigure` and `-backend-config=backend.hcl`. Do not run `terraform init -reconfigure` by itself: Terraform then has no backend values and prompts for them. `-reconfigure` does not migrate state.

Review the plan before confirming `terraform apply`.

`terraform init` needs network and DNS access to both `registry.terraform.io` (provider downloads) and the Azure Blob endpoint in `backend.hcl` (remote state). DNS lookup failures for either host must be resolved on the machine or network before initialization can complete; they are not fixed by changing Terraform configuration.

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

After `terraform destroy`, you can remove the bootstrap storage account with the guarded cleanup script. This permanently deletes the remote Terraform state and container, so back up anything you need first. The script reads resource details from `backend.hcl`, verifies the selected subscription, and requires typed confirmation. By default, it leaves the resource group in place:

```bash
bash scripts/destroy-bootstrap.sh
```

To also delete the resource group, use `--delete-resource-group`. The script only allows this if the group contains no resources besides the bootstrap storage account:

```bash
bash scripts/destroy-bootstrap.sh --delete-resource-group
```

Do not delete the backend while Terraform still needs its state. Keep or remove the local `backend.hcl` as appropriate after cleanup.

## Security notes

- `terraform.tfvars`, `backend.hcl`, Terraform state, and credentials are local sensitive files. Keep them out of source control and do not share them.
- `terraform.tfvars` and `backend.hcl` are ignored by the repository's `.gitignore`.
- The Azure Migrate project's geography cannot be changed after creation.
