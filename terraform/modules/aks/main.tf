data "azurerm_kubernetes_service_versions" "current" {
  location        = var.location
  include_preview = false
}

resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.cluster_name
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = var.cluster_name

  kubernetes_version = data.azurerm_kubernetes_service_versions.current.latest_version

  sku_tier = "Free"

  node_provisioning_profile {
    mode = "Manual"
  }

  identity {
    type = "SystemAssigned"
  }

  default_node_pool {
    name                 = var.node_pool_name
    vm_size              = "Standard_DS2_v2"
    auto_scaling_enabled = true
    min_count            = 1
    max_count            = 2
    os_disk_size_gb      = 30
    type                 = "VirtualMachineScaleSets"
  }

  linux_profile {
    admin_username = "azureuser"

    ssh_key {
      key_data = trimspace(file(pathexpand(var.ssh_public_key)))
    }
  }

  network_profile {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
  }
}