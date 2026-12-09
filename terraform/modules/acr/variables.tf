
variable "acr_name" {
  description = "Globally unique name for Azure Container Registry"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for ACR"
  type        = string
}

variable "location" {
  description = "Azure region for ACR"
  type        = string
}
