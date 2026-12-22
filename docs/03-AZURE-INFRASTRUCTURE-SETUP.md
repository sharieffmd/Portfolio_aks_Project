# 03 – Azure Infrastructure Setup and Validation

## 1. Objective

This document records the Azure infrastructure provisioned for the Portfolio AKS project using Terraform.

It covers the development resource group, AKS cluster, node pool, Azure Container Registry, managed identities, RBAC integration, networking and live Azure verification.

The infrastructure was provisioned and validated. AKS was subsequently stopped intentionally to avoid unnecessary Azure costs while project documentation is being completed.

## 2. Azure Environment

| Property | Value |
|---|---|
| Cloud provider | Microsoft Azure |
| Region | centralindia |
| Development resource group | rg-portfolio-aks-dev |
| AKS cluster | aks-portfolio-dev |
| Container registry | portfolioaksacr2026 |
| Terraform state resource group | rg-portfolio-aks-state |
| Terraform state storage account | portfolioaksstate2026 |

The Terraform state resource group is separate from the application infrastructure resource group.

## 3. Resource Group

The application infrastructure uses the existing resource group:

`rg-portfolio-aks-dev`

It is located in `centralindia`.

### Verification command

```powershell
az group show --name rg-portfolio-aks-dev --query "{name:name,location:location,id:id}" -o table
```

Verified result:

```text
Name                  Location
--------------------  ------------
rg-portfolio-aks-dev  centralindia
```

Terraform references this resource group using a data source rather than creating it in the root configuration.

## 4. Azure Resource Inventory

Verification command:

```powershell
az resource list --resource-group rg-portfolio-aks-dev --query "[].{name:name,type:type,location:location}" -o table
```

Verified inventory:

| Resource | Region |
|---|---|
| aks-portfolio-dev | centralindia |
| portfolioaksacr2026 | centralindia |

This is the resource inventory returned during documentation verification. It does not include resources in other resource groups.

## 5. Azure Kubernetes Service (AKS)

Cluster name: `aks-portfolio-dev`

### Cluster configuration

| Property | Verified value |
|---|---|
| Kubernetes version | 1.37.2 |
| Provisioning state | Succeeded |
| SKU tier | Free |
| Cluster power state during documentation | Stopped |
| Identity type | SystemAssigned |
| OIDC issuer | Enabled |

### Verification command

```powershell
az aks show --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --query "{name:name,kubernetesVersion:kubernetesVersion,provisioningState:provisioningState,powerState:powerState.code,sku:sku.tier}" -o table
```

Verified result:

```text
Name               KubernetesVersion    ProvisioningState    PowerState    Sku
-----------------  -------------------  -------------------  ------------  -----
aks-portfolio-dev  1.37.2               Succeeded            Stopped       Free
```

### Important distinction

`ProvisioningState = Succeeded` means Azure reports that the cluster resource was successfully provisioned.

`PowerState = Stopped` means the cluster is intentionally stopped. These properties describe different aspects of the resource.

## 6. AKS Node Pool

The cluster has a system node pool.

### Verified configuration

| Property | Value |
|---|---|
| Node pool | system |
| VM size | Standard_D2_v5 |
| Node count | 1 |
| Minimum nodes | 1 |
| Maximum nodes | 2 |
| Autoscaling | Enabled |
| Power state | Stopped |

### Verification command

```powershell
az aks nodepool list --resource-group rg-portfolio-aks-dev --cluster-name aks-portfolio-dev --query "[].{name:name,vmSize:vmSize,count:count,minCount:minCount,maxCount:maxCount,enableAutoScaling:enableAutoScaling,powerState:powerState.code}" -o table
```

### Important learning

AKS node autoscaling and Kubernetes HPA perform different functions:

- Cluster Autoscaler changes the number of worker nodes.
- HPA changes the number of application Pod replicas.

The Terraform configuration enables node-pool autoscaling between one and two nodes. The verification query was performed while the cluster was stopped, so it does not demonstrate live autoscaling activity.

## 7. Azure Container Registry (ACR)

Registry name:

`portfolioaksacr2026`

Login server:

`portfolioaksacr2026.azurecr.io`

### Verified configuration

| Property | Value |
|---|---|
| Registry name | portfolioaksacr2026 |
| Login server | portfolioaksacr2026.azurecr.io |
| SKU | Basic |
| Admin user | Disabled |
| Provisioning state | Succeeded |
| Region | centralindia |

### Verification command

```powershell
az acr show --name portfolioaksacr2026 --resource-group rg-portfolio-aks-dev --query "{name:name,loginServer:loginServer,sku:sku.name,adminUserEnabled:adminUserEnabled,provisioningState:provisioningState}" -o table
```

Verified result:

```text
Name                 LoginServer                     Sku    AdminUserEnabled    ProvisioningState
-------------------  ------------------------------  -----  ------------------  -------------------
portfolioaksacr2026  portfolioaksacr2026.azurecr.io  Basic  False               Succeeded
```

### Why disable the ACR admin account?

The project uses Azure RBAC and managed identity for AKS image-pull access instead of distributing registry admin credentials.

## 8. AKS Managed Identities

AKS uses a system-assigned cluster identity and a separate kubelet identity.

### Verification command

```powershell
az aks show --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --query "{clusterIdentity:identity.type,kubeletClientId:identityProfile.kubeletidentity.clientId,kubeletObjectId:identityProfile.kubeletidentity.objectId}" -o table
```

Verified results:

| Property | Value |
|---|---|
| Cluster identity | SystemAssigned |
| Kubelet client ID | 55cd0cc2-c03b-4a7b-ac21-27802ce4309b |
| Kubelet object ID | cb3770a9-10c9-4243-9474-396e5b1c32e9 |

### Cluster identity vs kubelet identity

**Cluster identity**

Used by the AKS control plane for Azure resource operations.

**Kubelet identity**

Used by worker nodes for operations such as pulling private images from Azure Container Registry.

The project assigns ACR image-pull permission to the kubelet identity.

## 9. AKS–ACR Integration Using RBAC

Terraform implements the following role assignment:

```hcl
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = module.acr.acr_id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
  principal_type       = "ServicePrincipal"
}
```

### Verification command

```powershell
$ACR_ID = az acr show --name portfolioaksacr2026 --resource-group rg-portfolio-aks-dev --query id -o tsv

$KUBELET_ID = az aks show --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --query identityProfile.kubeletidentity.objectId -o tsv

az role assignment list --assignee $KUBELET_ID --scope $ACR_ID --query "[].{role:roleDefinitionName,scope:scope}" -o table
```

Verified result:

```text
Role     Scope
-------  ----------------------------------------------------------------
AcrPull  .../registries/portfolioaksacr2026
```

This confirms the kubelet identity has `AcrPull` permission at the ACR resource scope.

### Image-pull workflow

```text
Azure Container Registry
          |
          | AcrPull RBAC permission
          |
AKS Kubelet Managed Identity
          |
          |
AKS Worker Nodes
          |
          |
Pull Private Container Images
```

## 10. AKS Networking

The deployed AKS networking configuration was inspected using Azure CLI.

### Verification command

```powershell
az aks show --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --query "{networkPlugin:networkProfile.networkPlugin,networkPolicy:networkProfile.networkPolicy,loadBalancerSku:networkProfile.loadBalancerSku,serviceCidr:networkProfile.serviceCidr,dnsServiceIP:networkProfile.dnsServiceIP,outboundType:networkProfile.outboundType}" -o yaml
```

Verified output:

```yaml
dnsServiceIP: null
loadBalancerSku: standard
networkPlugin: azure
networkPolicy: none
outboundType: loadBalancer
serviceCidr: 10.0.0.0/16
```

### Networking explanation

| Setting | Value | Explanation |
|---|---|---|
| Network plugin | azure | Azure CNI networking |
| Network policy | none | No network policy configured through this setting |
| Load balancer | standard | Standard Azure Load Balancer |
| Service CIDR | 10.0.0.0/16 | Kubernetes Service IP range |
| DNS service IP | null | No explicit DNS service IP returned |
| Outbound type | loadBalancer | Load balancer provides outbound connectivity |

Do not infer a custom VNet, subnet architecture or network policy implementation from this configuration alone.

## 11. OIDC Issuer and Workload Identity

The AKS cluster has OIDC issuer enabled.

### Verification command

```powershell
az aks show --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --query "{oidcIssuerEnabled:oidcIssuerProfile.enabled,oidcIssuerUrl:oidcIssuerProfile.issuerUrl,workloadIdentityEnabled:securityProfile.workloadIdentity.enabled}" -o yaml
```

Verified result:

```yaml
oidcIssuerEnabled: true
oidcIssuerUrl: <cluster OIDC issuer URL>
workloadIdentityEnabled: null
```

### Important distinction

Enabling the OIDC issuer does not automatically configure AKS Workload Identity.

The verification output confirms:

- OIDC issuer enabled.
- OIDC issuer URL available.
- Workload Identity not reported as enabled.

Therefore, do not claim application workload identity integration as completed.

## 12. Infrastructure Provisioning Flow

Terraform provisions the development infrastructure using reusable modules.

```text
Terraform Development Root Module
              |
              v
       Existing Resource Group
              |
       +------+------+
       |             |
       v             v
   AKS Module     ACR Module
       |             |
       v             v
   AKS Cluster    Container Registry
       |             |
       +------+------+
              |
              v
       AcrPull RBAC Assignment
              |
              v
      AKS Can Pull Private Images
```

## 13. Cost Management and Cluster Shutdown

After completing infrastructure provisioning, AKS was stopped intentionally while the project moved into documentation work.

Reason:

- Avoid unnecessary Azure costs.
- No active Kubernetes implementation or testing was required during this documentation phase.
- Preserve the infrastructure for later continuation.

The cluster was verified as:

`PowerState = Stopped`

Do not confuse stopping AKS with deleting the cluster or its Terraform configuration.

Before resuming Kubernetes implementation, check the cluster status and start it when required.

## 14. Completed Infrastructure Validation

- [x] Development resource group verified.
- [x] AKS cluster verified.
- [x] Kubernetes version verified.
- [x] Node pool configuration verified.
- [x] ACR configuration verified.
- [x] Cluster managed identity verified.
- [x] Kubelet managed identity verified.
- [x] AcrPull role assignment verified.
- [x] AKS networking configuration inspected.
- [x] OIDC issuer configuration inspected.
- [x] Azure resource inventory captured.
- [x] AKS intentionally stopped for cost management.

## 15. Interview Explanation

"We provisioned our Azure infrastructure using Terraform. The development environment includes an AKS cluster and Azure Container Registry in Central India. AKS uses a system-assigned managed identity and a separate kubelet identity. We integrated AKS with ACR by granting AcrPull permission to the kubelet identity through Azure RBAC, avoiding registry admin credentials. The cluster uses Azure CNI networking and a Standard Load Balancer. We also enabled the OIDC issuer for future identity integrations. After completing infrastructure validation, we stopped AKS temporarily to control costs."

## 16. Related Project Files

| File | Purpose |
|---|---|
| `terraform/dev/main.tf` | Root infrastructure configuration |
| `terraform/modules/aks/` | AKS module |
| `terraform/modules/acr/` | ACR module |
| `pipelines/infrastructure/terraform-plan.yml` | Terraform Plan pipeline |
| `pipelines/infrastructure/terraform-apply.yml` | Terraform Apply pipeline |
| `docs/02-TERRAFORM-INFRASTRUCTURE.md` | Terraform implementation documentation |
| `docs/AZURE_DEVOPS_SECURITY_AND_PERMISSIONS.md` | Azure DevOps security and permissions |

**Next document:** `04-ACR-IMAGE-BUILD-AND-PUBLISH.md` – container image builds, image tags, registry authentication, publishing and verification.