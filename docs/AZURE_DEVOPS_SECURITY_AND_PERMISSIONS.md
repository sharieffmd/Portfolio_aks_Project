# Azure DevOps Security and Permissions

## 1. Purpose

This document records the identities, authentication methods, Azure RBAC
assignments, SSH key handling, and Azure DevOps pipeline permissions
configured for the `Portfolio_aks_Project`.

## 2. High-level architecture

-   **GitHub** stores the project source code, Terraform configuration,
    and pipeline YAML files.
-   **Azure DevOps** checks out the repository and runs CI/CD pipelines.
-   **Microsoft Azure** hosts the infrastructure managed by Terraform,
    including AKS, ACR, and Terraform remote-state storage.

Azure DevOps uses a service connection to authenticate to Azure. Azure
RBAC determines what that identity is allowed to do.

## 3. Azure Resource Manager service connection

  -----------------------------------------------------------------------
  Property                            Configured value
  ----------------------------------- -----------------------------------
  Service connection name             `sc-portfolio-aks-wif`

  Connection type                     Azure Resource Manager

  Authentication                      Workload Identity Federation (WIF)

  Identity                            Microsoft Entra ID
                                      application/service principal

  Azure scope selected                Subscription
                                      `Azure subscription 1`, restricted
                                      to `rg-portfolio-aks-dev`

  Client secret                       Not required
  -----------------------------------------------------------------------

### Why it was created

The service connection gives Azure DevOps an authenticated identity with
which to access Azure. The Terraform pipeline uses it through the
`AzureCLI@2` task:

``` yaml
- task: AzureCLI@2
  inputs:
    azureSubscription: 'sc-portfolio-aks-wif'
```

WIF avoids storing a long-lived client secret in the pipeline. The
service connection establishes the identity; Azure RBAC roles determine
what that identity can do.

## 4. Azure RBAC assignments for the Azure DevOps identity

The service principal associated with `sc-portfolio-aks-wif` was
assigned these roles.

### 4.1 Contributor

  Item          Value
  ------------- ---------------------------------------
  Role          `Contributor`
  Scope         Resource group `rg-portfolio-aks-dev`
  Assigned to   Azure DevOps service principal

**Purpose:** Allows the pipeline identity to read and manage Azure
resources within the Dev resource group. This supports Terraform
infrastructure management, including future approved Apply operations.

**Limitation:** Contributor does not grant permission to create or
modify Azure role assignments. If Terraform later needs to manage RBAC
role assignments, assess the required authorization separately. Do not
grant broader permissions without a specific need.

### 4.2 Storage Blob Data Contributor

  Item          Value
  ------------- -----------------------------------------
  Role          `Storage Blob Data Contributor`
  Scope         Storage account `portfolioaksstate2026`
  Assigned to   Azure DevOps service principal

**Purpose:** Allows Terraform in the pipeline to access the Azure Blob
Storage remote-state object.

The configured backend is:

``` hcl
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

This role allows Terraform to read and write the remote state using
Azure AD authentication rather than a storage account key.

### 4.3 AcrPush

  Item          Value
  ------------- ------------------------------------------------
  Role          `AcrPush`
  Scope         Azure Container Registry `portfolioaksacr2026`
  Assigned to   Azure DevOps service principal

**Purpose:** Allows a future application CI pipeline to push built
container images to ACR, for example:

``` text
goal-tracker-frontend:v1.0
goal-tracker-backend:v1.0
```

This permission is for publishing application images. It is not the
permission AKS uses to pull images.

## 5. SSH key and Azure DevOps Secure Files

An SSH key pair was created for the AKS Linux node configuration.

  -------------------------------------------------------------------------
  File                      Purpose                 Location
  ------------------------- ----------------------- -----------------------
  `portfolio-aks-dev`       Private key             Kept on the user's
                                                    Windows machine

  `portfolio-aks-dev.pub`   Public key              Windows machine and
                                                    Azure DevOps Secure
                                                    Files
  -------------------------------------------------------------------------

The local public-key path is:

``` text
C:\Users\mdmsh\.ssh\portfolio-aks-dev.pub
```

Only the public key (`portfolio-aks-dev.pub`) was uploaded to **Azure
DevOps → Pipelines → Library → Secure files**. The private key was not
uploaded.

### Why the public key is needed

The AKS Terraform module reads the public key from a file:

``` hcl
linux_profile {
  admin_username = "azureuser"

  ssh_key {
    key_data = trimspace(file(pathexpand(var.ssh_public_key)))
  }
}
```

The hosted Ubuntu pipeline agent cannot read a file from the user's
Windows laptop. The pipeline downloads the public key from Secure Files
and passes its temporary path to Terraform:

``` yaml
- task: DownloadSecureFile@1
  name: sshPublicKey
  displayName: 'Download AKS SSH public key'
  inputs:
    secureFile: 'portfolio-aks-dev.pub'
```

The path is passed to the Azure CLI task through:

``` yaml
env:
  SSH_PUBLIC_KEY_PATH: $(sshPublicKey.secureFilePath)
```

The private key stays on the user's machine and must never be uploaded
to Secure Files or committed to Git.

## 6. AKS kubelet identity: AcrPull

A separate role assignment gives the AKS kubelet identity permission to
pull images from ACR.

The Terraform configuration is:

``` hcl
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = module.acr.acr_id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
  principal_type       = "ServicePrincipal"
}
```

  Item          Value
  ------------- ---------------------------
  Role          `AcrPull`
  Scope         ACR `portfolioaksacr2026`
  Assigned to   AKS kubelet identity

**Purpose:** Allows AKS nodes to pull container images from ACR when
workloads are deployed.

-   **Azure DevOps service principal --- AcrPush:** pushes images into
    ACR.
-   **AKS kubelet identity --- AcrPull:** pulls images from ACR.

## 7. Azure CLI user's local state access

The user's own Azure CLI identity was also granted
`Storage Blob Data Contributor` on `portfolioaksstate2026`.

This is separate from the Azure DevOps service principal's assignment.
It allows local Terraform commands, authenticated through the user's
Azure CLI/Azure AD identity, to access the remote state.

## 8. Azure DevOps pipeline permissions

Azure RBAC and Azure DevOps pipeline permissions are different
authorization layers.

The Terraform pipeline was explicitly authorized to use:

1.  **Service connection:** `sc-portfolio-aks-wif`
2.  **Secure file:** `portfolio-aks-dev.pub`

The pipeline was added to the respective Pipeline permissions lists.
Open access for all pipelines was not enabled.

These permissions allow the pipeline to use the service connection and
download the secure file. They do not replace the Azure RBAC roles
described above.

## 9. Permission summary

  -------------------------------------------------------------------------------
  Identity or       Role / permission Scope or resource         Reason
  principal                                                     
  ----------------- ----------------- ------------------------- -----------------
  Azure DevOps      Contributor       `rg-portfolio-aks-dev`    Manage Dev
  service principal                                             resource-group
                                                                resources

  Azure DevOps      Storage Blob Data `portfolioaksstate2026`   Read and write
  service principal Contributor                                 Terraform remote
                                                                state

  Azure DevOps      AcrPush           `portfolioaksacr2026`     Push application
  service principal                                             images

  AKS kubelet       AcrPull           `portfolioaksacr2026`     Pull application
  identity                                                      images

  User's Azure CLI  Storage Blob Data `portfolioaksstate2026`   Access remote
  identity          Contributor                                 state from the
                                                                local machine

  Terraform         Service           `sc-portfolio-aks-wif`    Use Azure
  pipeline          connection                                  authentication
                    authorization                               

  Terraform         Secure file       `portfolio-aks-dev.pub`   Download the SSH
  pipeline          authorization                               public key
  -------------------------------------------------------------------------------

## 10. Current implementation status

The following items were confirmed during project setup:

-   Azure Resource Manager service connection `sc-portfolio-aks-wif`
    created with Workload Identity Federation.
-   Contributor assigned to the service principal at
    `rg-portfolio-aks-dev`.
-   Storage Blob Data Contributor assigned to the service principal at
    `portfolioaksstate2026`.
-   AcrPush assigned to the service principal at `portfolioaksacr2026`.
-   SSH public key uploaded to Azure DevOps Secure Files.
-   Terraform pipeline authorized to use the service connection and
    secure file.
-   AKS kubelet identity has AcrPull on `portfolioaksacr2026`.
-   Terraform Plan pipeline successfully initialized the remote backend,
    validated the configuration, and generated a plan.
-   The successful plan reported:
    `No changes. Your infrastructure matches the configuration.`
-   The Plan pipeline was updated to save and publish the
    `terraform-plan` artifact.

The separate Terraform Apply pipeline and its approval gate are the next
implementation steps; they are not yet complete.

## 11. Key concepts to remember

  -----------------------------------------------------------------------
  Concept                             Meaning
  ----------------------------------- -----------------------------------
  Service connection                  Establishes the identity and
                                      authentication used by Azure DevOps
                                      to connect to Azure

  Workload Identity Federation        Authenticates without storing a
                                      long-lived client secret

  Azure RBAC                          Defines what an identity is allowed
                                      to do on an Azure scope or resource

  Contributor                         Allows resource management, but
                                      does not itself grant
                                      role-assignment administration

  Storage Blob Data Contributor       Allows data access to blobs,
                                      including Terraform remote state

  AcrPush                             Allows an identity to push images
                                      to ACR

  AcrPull                             Allows an identity to pull images
                                      from ACR

  SSH public key                      Configures public-key
                                      authentication for AKS Linux nodes

  Secure Files                        Makes a protected file available to
                                      an authorized pipeline

  Pipeline permissions                Controls which Azure DevOps
                                      pipelines may use a service
                                      connection or secure file
  -----------------------------------------------------------------------

**Remember:** Service Connection = identity and authentication. Azure
RBAC = what that identity can do. SSH public key = AKS Linux node access
configuration. Secure Files = how the pipeline receives that public key.
These are separate mechanisms.
