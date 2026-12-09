variable "location" {
  description = "Azure region for AKS"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for AKS"
  type        = string
}

variable "cluster_name" {
  description = "AKS cluster name"
  type        = string
}

variable "node_pool_name" {
  description = "AKS system node pool name"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key for AKS Linux nodes"
  type        = string
}