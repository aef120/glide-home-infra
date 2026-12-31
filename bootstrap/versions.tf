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

  # No backend block. This stack creates the storage account that every other
  # state file lives in, so its own state stays in a local file on your machine.
}

provider "azurerm" {
  features {}

  # Both IDs are set here on purpose. Terraform can then only touch the
  # subscription named in terraform.tfvars, whichever account the Azure CLI
  # happens to be signed in to.
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id

  # Each Azure service has to be switched on ("registered") once per subscription
  # before anything of that kind can be created. A new subscription starts with
  # most of them off. You do it here, as the owner, so the pipeline never needs to.
  resource_providers_to_register = [
    "Microsoft.Storage",         # the state storage account
    "Microsoft.ManagedIdentity", # the pipeline identity
    "Microsoft.Web",             # Static Web Apps and App Service
  ]
}
