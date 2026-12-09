terraform {
  backend "azurerm" {
    resource_group_name  = "rg-portfolio-aks-state"
    storage_account_name = "portfolioaksstate2026"
    container_name       = "tfstate"
    key                  = "dev.terraform.tfstate"
    use_azuread_auth     = true
  }
}