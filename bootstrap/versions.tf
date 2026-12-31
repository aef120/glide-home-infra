terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }

  # Local state: this stack creates the storage account the other state files use.
}

provider "azurerm" {
  features {}

  # Set explicitly so this can't run against another subscription.
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id

  # Registered here because the pipeline identity isn't allowed to.
  resource_providers_to_register = [
    "Microsoft.Storage",
    "Microsoft.ManagedIdentity",
    "Microsoft.Web",
  ]
}
