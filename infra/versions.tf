terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
  }

  # storage_account_name and key (<environment>.tfstate) are passed at init.
  backend "azurerm" {
    container_name   = "tfstate"
    use_azuread_auth = true
  }
}

provider "azurerm" {
  features {}

  # The subscription comes from ARM_SUBSCRIPTION_ID.

  # Already registered by bootstrap.
  resource_provider_registrations = "none"
}
