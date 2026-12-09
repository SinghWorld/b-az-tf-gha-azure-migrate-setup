# Azure Migrate project (VMware discovery)

Terraform setup for an Azure Migrate project in a personal Azure subscription.
It covers discovery only. Migration comes later.

## What gets created

- Resource group for the project
- Storage account used by the Azure Migrate project
- Azure Migrate project (via the AzAPI provider)
- `Microsoft.Migrate` resource provider registration

Terraform state lives in a separate storage account, created by `bootstrap.sh`.

## Before you start

- [ ] Azure CLI installed and `az login` done
- [ ] Terraform 1.6 or newer
- [ ] A service principal with Contributor on the subscription
- [ ] The account running `bootstrap.sh` can assign roles (Owner or User Access Administrator)

```sh
# Login with Service Principal
az login --service-principal -u <client-id> -p <client-secret> --tenant <tenant-id>

# Set subscription
az account set --subscription "DevOpsLearning"
```
- export SP_CLIENT_ID="$ARM_CLIENT_ID"
- export ARM_CLIENT_ID="xxxxxxxxxxxxx-xxxxxxxxxxxx-xxxx-xxxxxxxxxxxxxx"
- export ARM_CLIENT_SECRET="xxxxxxxxxxxxx-xxxxxxxxxxxx-xxxx-xxxxxxxxxxxxxx"
- export ARM_TENANT_ID="xxxxxxxxxxxxx-xxxxxxxxxxxx-xxxx-xxxxxxxxxxxxxx"
- export ARM_SUBSCRIPTION_ID="xxxxxxxxxxxxx-xxxxxxxxxxxx-xxxx-xxxxxxxxxxxxxx"

The script also uses the Azure CLI (az account show), so make sure you’ve run az login and selected the subscription first:

```sh
az account set --subscription "$ARM_SUBSCRIPTION_ID"
bash azure-migrate/scripts/bootstrap.sh
```

## Steps

1. [ ] Edit `terraform.tfvars` with your IDs, names and tags.
       The storage account name must be globally unique.
2. [ ] Run the bootstrap script:
       ```bash
       export SP_CLIENT_ID="<service principal app id>"
       ./bootstrap.sh
       ```
3. [ ] Export the secret so both the backend and the providers can use it:
       ```bash
       export ARM_CLIENT_SECRET="<secret>"
       export TF_VAR_client_secret="<secret>"
       ```
4. [ ] Initialise, review, apply:
       ```bash
       terraform init -backend-config=backend.hcl
       terraform plan
       terraform apply
       ```

## After apply

- [ ] Open the project in the Azure portal
- [ ] Under Servers, click Discover to add the Discovery and Assessment tool
- [ ] Generate the project key and deploy the appliance OVA in vCenter
- [ ] Let discovery run 2 to 4 weeks before building performance-based assessments

## Good to know

- The project's geography can't be changed once created.
- Whoever registers the appliance needs rights to create Entra app registrations.
- Never commit `terraform.tfvars`, `backend.hcl` or state files.
- If apply fails on the API version, try `2023-01-01` in `main.tf`.

## Clean up

```bash
terraform destroy
az group delete -n rg-tfstate-aue   # only if you're done with the state storage too
```