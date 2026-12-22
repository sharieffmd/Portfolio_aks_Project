# 02 – Terraform Infrastructure and Automation

## 1. Objective

This milestone implements Infrastructure as Code (IaC) using Terraform to provision and manage the Azure infrastructure required for the Portfolio AKS project.

It covers:

- Terraform project and module structure.
- Azure Blob Storage remote state.
- AzureRM provider configuration.
- Development environment configuration.
- AKS and ACR provisioning.
- AKS-to-ACR managed identity integration.
- Azure DevOps Terraform Plan and Apply pipelines.
- Workload Identity Federation (OIDC).
- Infrastructure validation and troubleshooting.

## 2. Terraform Architecture

The project uses a root module for the development environment and reusable child modules for AKS and ACR.

```text
terraform/
├── dev/
│   ├── backend.tf
│   ├── main.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── terraform.tfvars
│   └── .terraform.lock.hcl
│
├── modules/
│   ├── aks/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── output.tf
│   │
│   ├── acr/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── output.tf
│   │
│   ├── keyvault/
│   └── ServicePrincipal/
│
├── pipeline/
├── scripts/
└── staging/
```

The `dev` directory is the root Terraform configuration for the development environment.

The AKS and ACR modules separate infrastructure resources into reusable components.

Note: The presence of `keyvault`, `ServicePrincipal`, and `staging` directories does not by itself establish that their implementations are complete or deployed.

## 3. Terraform and Provider Versions

Local environment verification:

```powershell
terraform -chdir=terraform/dev version
```

Verified output:

```text
Terraform v1.17.2
on windows_amd64

provider registry.terraform.io/hashicorp/azurerm v4.58.0
```

Provider configuration in `terraform/dev/provider.tf`:

```hcl
terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.58.0"
    }
  }
}

provider "azurerm" {
  features {}
}
```

Explanation:

- Terraform version must be at least 1.9.0.
- AzureRM is the official Terraform provider for Microsoft Azure.
- `~> 4.58.0` permits compatible 4.58 patch releases.
- `features {}` is required by the AzureRM provider configuration.

The local Terraform installation and Azure DevOps pipelines both use Terraform 1.17.2.

## 4. Azure Remote State Configuration

Terraform state stores information about the infrastructure managed by Terraform.

Instead of relying only on a local state file, this project uses Azure Blob Storage as the remote backend.

Configuration in `terraform/dev/backend.tf`:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-portfolio-aks-state"
    storage_account_name = "portfolioaksstate2026"
    container_name       = "tfstate"
    key                  = "dev.terraform.tfstate"
    use_azuread_auth     = true
  }
}
```

### Remote state configuration

| Setting | Value |
|---|---|
| Backend | azurerm |
| Resource group | rg-portfolio-aks-state |
| Storage account | portfolioaksstate2026 |
| Container | tfstate |
| State key | dev.terraform.tfstate |
| Authentication | Azure AD |

The state storage resource group is separate from the application infrastructure resource group.

### Why remote state?

- Centralized infrastructure state.
- Shared state access for authorized pipeline users.
- State persistence independent of a developer's workstation.
- Azure RBAC-based access control.
- Azure Blob Storage state locking and consistency mechanisms.

`use_azuread_auth = true` enables Microsoft Entra ID authentication for the backend rather than relying on storage account keys.

## 5. Development Environment Configuration

The root module uses `terraform/dev/variables.tf`.

```hcl
variable "location" {
  description = "Azure region for Dev resources"
  type        = string
  default     = "centralindia"
}

variable "resource_group_name" {
  description = "Existing Dev resource group"
  type        = string
  default     = "rg-portfolio-aks-dev"
}

variable "cluster_name" {
  description = "AKS cluster name"
  type        = string
  default     = "aks-portfolio-dev"
}

variable "node_pool_name" {
  description = "AKS system node pool name"
  type        = string
  default     = "system"
}

variable "ssh_public_key" {
  description = "Path to AKS SSH public key"
  type        = string
}
```

Environment values in `terraform/dev/terraform.tfvars`:

```hcl
location            = "centralindia"
resource_group_name = "rg-portfolio-aks-dev"
cluster_name        = "aks-portfolio-dev"
node_pool_name      = "system"
ssh_public_key      = "C:/Users/mdmsh/.ssh/portfolio-aks-dev.pub"
```

The SSH public key is used to configure Linux node access.

The private SSH key is not referenced by this configuration.

The public-key path is specific to the original Windows workstation. A different workstation needs its own valid public-key path.

## 6. Root Module – Infrastructure Composition

The root configuration in `terraform/dev/main.tf`:

```hcl
data "azurerm_resource_group" "dev" {
  name = var.resource_group_name
}

module "aks" {
  source = "../modules/aks"

  location            = var.location
  resource_group_name = data.azurerm_resource_group.dev.name
  cluster_name        = var.cluster_name
  node_pool_name      = var.node_pool_name
  ssh_public_key      = var.ssh_public_key
}

module "acr" {
  source = "../modules/acr"

  acr_name            = "portfolioaksacr2026"
  resource_group_name = data.azurerm_resource_group.dev.name
  location            = var.location
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = module.acr.acr_id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
  principal_type       = "ServicePrincipal"
}
```

### How this works

1. Terraform looks up the existing development resource group.
2. The AKS module provisions the Kubernetes cluster.
3. The ACR module provisions the container registry.
4. The AKS module exposes the kubelet identity object ID.
5. The ACR module exposes the registry resource ID.
6. Terraform assigns the `AcrPull` role to the AKS kubelet identity.

This allows AKS to pull private images from ACR.

The resource group is looked up through a Terraform data source; this root configuration does not create it.

## 7. AKS Terraform Module

Location: `terraform/modules/aks/`

The AKS module uses:

```hcl
data "azurerm_kubernetes_service_versions" "current" {
  location        = var.location
  include_preview = false
}
```

This retrieves available non-preview Kubernetes versions for the specified Azure region.

The cluster resource uses the returned latest version.

### AKS configuration

| Setting | Value |
|---|---|
| Cluster | aks-portfolio-dev |
| SKU tier | Free |
| Identity | SystemAssigned |
| OIDC issuer | Enabled |
| Node provisioning | Manual |
| Node pool | system |
| VM size | Standard_D2_v5 |
| Autoscaling | Enabled |
| Minimum nodes | 1 |
| Maximum nodes | 2 |
| OS disk | 30 GB |
| Node type | VirtualMachineScaleSets |
| Network plugin | Azure |
| Load balancer | Standard |
| Linux admin | azureuser |

The node pool configuration:

```hcl
default_node_pool {
  name                 = var.node_pool_name
  vm_size              = "Standard_D2_v5"
  auto_scaling_enabled = true
  min_count            = 1
  max_count            = 2
  os_disk_size_gb      = 30
  type                 = "VirtualMachineScaleSets"

  upgrade_settings {
    drain_timeout_in_minutes      = 0
    max_surge                     = "10%"
    node_soak_duration_in_minutes = 0
  }
}
```

### Important concepts

**System-assigned managed identity**

Azure creates and manages an identity associated with the AKS resource.

**Kubelet identity**

The kubelet identity is used by AKS nodes for operations such as pulling private container images.

**OIDC issuer**

Enables the cluster's OIDC issuer endpoint. This supports workload identity integrations, but enabling the issuer alone does not mean application workload identity has been configured.

**Node autoscaling**

The node pool can scale between one and two nodes. This is different from Kubernetes HPA, which scales application Pod replicas.

**Azure CNI**

The cluster uses the Azure network plugin and Standard Load Balancer.

### AKS module outputs

Defined in `terraform/modules/aks/output.tf`:

- `cluster_name`
- `cluster_id`
- `kubernetes_version`
- `kubelet_identity_object_id`

The kubelet identity output is consumed by the root module's ACR role assignment.

## 8. ACR Terraform Module

Location: `terraform/modules/acr/`

Resource configuration:

```hcl
resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = var.resource_group_name
  location            = var.location

  sku           = "Basic"
  admin_enabled = false
}
```

### ACR configuration

| Setting | Value |
|---|---|
| Registry name | portfolioaksacr2026 |
| SKU | Basic |
| Admin account | Disabled |
| Resource group | rg-portfolio-aks-dev |
| Region | centralindia |

### Why disable the admin account?

The project uses managed identity and Azure RBAC for AKS-to-ACR access instead of relying on a shared registry username and password.

### ACR module outputs

Defined in `terraform/modules/acr/output.tf`:

- `acr_name`
- `acr_login_server`
- `acr_id`

The registry resource ID is passed into the root module's `AcrPull` role assignment.

## 9. AKS and ACR Integration

The integration is implemented using this role assignment:

```hcl
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = module.acr.acr_id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
  principal_type       = "ServicePrincipal"
}
```

The role is assigned at the ACR resource scope.

The kubelet identity receives permission to pull images.

### Integration flow

```text
Azure Container Registry
          |
          | AcrPull permission
          |
AKS Kubelet Managed Identity
          |
          |
AKS Nodes
          |
          |
Pull private container images
```

This avoids putting ACR admin credentials into Kubernetes deployment configuration.

## 10. Azure DevOps Infrastructure Pipelines

Two separate YAML pipelines are used:

```text
pipelines/
└── infrastructure/
    ├── terraform-plan.yml
    └── terraform-apply.yml
```

The Plan pipeline calculates the infrastructure changes.

The Apply pipeline consumes the previously generated plan.

### Azure DevOps service connection

The project uses:

`sc-portfolio-aks-wif`

Authentication method: Workload Identity Federation.

The configured service principal permissions include:

- Contributor on `rg-portfolio-aks-dev`.
- Storage Blob Data Contributor on `portfolioaksstate2026`.
- AcrPush on the Azure Container Registry.

These permissions support infrastructure management, remote-state access and registry image publishing.

## 11. Terraform Plan Pipeline

File: `pipelines/infrastructure/terraform-plan.yml`

### Trigger configuration

- Branch: `main`.
- Pull-request validation: `main`.
- Path filters: `terraform/**` and the Plan pipeline YAML.

### Pipeline configuration

| Setting | Value |
|---|---|
| Agent | ubuntu-latest |
| Terraform | 1.17.2 |
| Service connection | sc-portfolio-aks-wif |
| SSH public key | portfolio-aks-dev.pub |

### Pipeline stages

1. Download the SSH public key using `DownloadSecureFile@1`.
2. Install Terraform 1.17.2.
3. Authenticate to Azure using `AzureCLI@2`.
4. Configure OIDC authentication.
5. Check Terraform formatting.
6. Initialize Terraform.
7. Validate Terraform configuration.
8. Generate Terraform plan.
9. Publish the saved plan as a pipeline artifact.

### OIDC environment configuration

```bash
export ARM_USE_OIDC=true
export ARM_USE_CLI=false
export ARM_USE_AZUREAD=true
export ARM_CLIENT_ID="$servicePrincipalId"
export ARM_TENANT_ID="$tenantId"
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_OIDC_TOKEN="$idToken"
```

This uses the federated identity token supplied by the Azure DevOps service connection.

No long-lived Azure client secret is stored in the pipeline YAML.

### Terraform commands

```bash
terraform fmt -check -recursive
```

Checks formatting without changing files.

```bash
terraform -chdir=terraform/dev init -input=false -no-color
```

Initializes Terraform and the Azure remote backend.

```bash
terraform -chdir=terraform/dev validate -no-color
```

Validates Terraform configuration syntax and internal consistency.

```bash
terraform -chdir=terraform/dev plan \
  -input=false \
  -no-color \
  -out="$(Build.ArtifactStagingDirectory)/tfplan" \
  -var="ssh_public_key=${SSH_PUBLIC_KEY_PATH}"
```

Generates and saves the execution plan.

### Plan artifact

The pipeline publishes:

`terraform-plan`

The saved file is:

`tfplan`

The Plan pipeline does not apply infrastructure changes.

## 12. Terraform Apply Pipeline

File: `pipelines/infrastructure/terraform-apply.yml`

### Trigger configuration

```yaml
trigger: none
pr: none
```

The pipeline uses a pipeline resource named `terraformPlan` to reference the Plan pipeline.

### Deployment environment

```yaml
environment: 'terraform-dev-approval'
```

This is the Azure DevOps deployment environment used by the Apply job.

Approval enforcement depends on the checks configured for this environment.

### Apply execution

The pipeline:

1. Checks out the repository.
2. Downloads the `terraform-plan` artifact from the Plan pipeline.
3. Installs Terraform 1.17.2.
4. Authenticates to Azure using OIDC.
5. Checks that the saved plan exists.
6. Initializes the Terraform backend.
7. Applies the saved plan.

### Saved plan validation

```bash
PLAN_FILE="$(Pipeline.Workspace)/terraformPlan/terraform-plan/tfplan"

if [ ! -f "$PLAN_FILE" ]; then
  echo "ERROR: Saved Terraform plan not found."
  exit 1
fi
```

### Applying the saved plan

```bash
terraform -chdir=terraform/dev apply \
  -input=false \
  -no-color \
  "$PLAN_FILE"
```

The pipeline applies the previously generated plan rather than generating a new plan during the Apply job.

## 13. Plan and Apply Workflow

```text
Developer pushes Terraform changes
              |
              v
     Terraform Plan Pipeline
              |
              v
       Install Terraform
              |
              v
       Azure OIDC Login
              |
              v
        Terraform Init
              |
              v
       Terraform Validate
              |
              v
        Terraform Plan
              |
              v
    Publish tfplan Artifact
              |
              v
      Terraform Apply Pipeline
              |
              v
       Download tfplan
              |
              v
       Deployment Environment
              |
              v
        Azure OIDC Login
              |
              v
        Terraform Init
              |
              v
      Apply Saved Terraform Plan
              |
              v
       Azure Infrastructure
```

## 14. Validation Evidence

The project completed the Terraform Plan and Apply pipeline implementation.

Recorded validation:

- Terraform Plan pipeline passed.
- Terraform Apply pipeline succeeded.
- Apply reported zero changes on the recorded validation run.
- Remote backend configuration was used.
- Workload Identity Federation was used for Azure authentication.

Local Terraform version verification:

```text
Terraform v1.17.2
on windows_amd64

provider registry.terraform.io/hashicorp/azurerm v4.58.0
```

A zero-change Apply means Terraform found no infrastructure changes to apply in that particular run. It does not mean the infrastructure was never created.

## 15. Troubleshooting and Lessons Learned

### Remote state

Terraform uses Azure Blob Storage for centralized state.

When working with remote state, ensure the pipeline identity has the required storage data-plane permissions.

The project uses Azure AD authentication for the backend.

### SSH public key

The Plan pipeline downloads the public key using a secure-file task.

The resulting path is passed to Terraform as `ssh_public_key`.

A missing or incorrectly configured secure file will prevent the plan from receiving the required SSH key.

### OIDC authentication

The Azure DevOps service connection must have a correctly configured federated identity relationship.

The pipeline exports the required `ARM_*` variables from the service connection environment.

No client secret is required for this authentication flow.

### Plan and Apply separation

The Plan pipeline creates the saved plan artifact.

The Apply pipeline must download the correct artifact and use the expected path.

The pipeline explicitly checks whether the saved plan exists before applying it.

### Local Terraform state and generated files

The project excludes generated Terraform working files and local state from Git.

The `.terraform/terraform.tfstate` path is included in `.gitignore`.

Never commit local Terraform state, plan files or sensitive credentials.

Verify that all state files and generated plans are excluded before pushing repository changes.

## 16. Important Interview Questions

**Q1. Why do we use Terraform modules?**

Modules organize infrastructure into reusable components. We separated AKS and ACR into individual modules so that the root environment configuration remains easier to maintain.

**Q2. Why use remote state?**

Remote state provides centralized infrastructure state, supports collaboration and allows access to be controlled through Azure permissions.

**Q3. What is the difference between Terraform Plan and Apply?**

Plan previews the infrastructure changes. Apply executes the planned changes.

**Q4. Why separate Plan and Apply pipelines?**

It provides better control over infrastructure changes. The Plan pipeline generates an artifact, and the Apply pipeline consumes the saved plan through a separate deployment workflow.

**Q5. What is Workload Identity Federation?**

It allows Azure DevOps to authenticate to Azure using a federated identity token instead of storing a long-lived client secret.

**Q6. Why does AKS need AcrPull?**

AKS nodes need permission to pull private container images from Azure Container Registry. We assign this role to the kubelet managed identity.

**Q7. What is the difference between AKS node autoscaling and HPA?**

Node autoscaling adjusts the number of Kubernetes worker nodes. HPA adjusts the number of application Pod replicas.

## 17. Completion Checklist

- [x] Terraform development environment configured.
- [x] Azure Blob Storage remote backend configured.
- [x] AzureRM provider configured.
- [x] AKS module implemented.
- [x] ACR module implemented.
- [x] AKS managed identity integration configured.
- [x] ACR AcrPull role assignment configured.
- [x] Azure DevOps Terraform Plan pipeline implemented.
- [x] Azure DevOps Terraform Apply pipeline implemented.
- [x] Workload Identity Federation configured.
- [x] Terraform Plan pipeline validated.
- [x] Terraform Apply pipeline validated.
- [x] Remote-state authentication configured.

## 18. Related Project Files

| File | Purpose |
|---|---|
| `terraform/dev/backend.tf` | Remote state |
| `terraform/dev/provider.tf` | Terraform and AzureRM provider |
| `terraform/dev/variables.tf` | Development inputs |
| `terraform/dev/terraform.tfvars` | Development values |
| `terraform/dev/main.tf` | Root infrastructure composition |
| `terraform/modules/aks/` | AKS module |
| `terraform/modules/acr/` | ACR module |
| `pipelines/infrastructure/terraform-plan.yml` | Plan pipeline |
| `pipelines/infrastructure/terraform-apply.yml` | Apply pipeline |
| `docs/AZURE_DEVOPS_SECURITY_AND_PERMISSIONS.md` | Azure DevOps security and permissions |

**Next document:** `03-AZURE-INFRASTRUCTURE-SETUP.md` – Azure resource group, AKS, ACR, networking, identities, permissions and infrastructure verification.