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
