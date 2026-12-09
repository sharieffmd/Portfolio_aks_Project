output "cluster_name" {
  description = "AKS cluster name"
  value       = azurerm_kubernetes_cluster.aks.name
}

output "cluster_id" {
  description = "AKS cluster resource ID"
  value       = azurerm_kubernetes_cluster.aks.id
}

output "kubernetes_version" {
  description = "AKS Kubernetes version"
  value       = azurerm_kubernetes_cluster.aks.kubernetes_version
}