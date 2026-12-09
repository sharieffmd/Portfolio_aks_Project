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