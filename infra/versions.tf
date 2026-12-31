terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
  }

  # Remote state. The storage account name and the state file name ("key") are
  # passed in at init time, so the same code serves every environment:
  #
  #   terraform init \
  #     -backend-config="storage_account_name=<name>" \
  #     -backend-config="key=uat.tfstate"
  #
  # use_azuread_auth signs in to storage with the caller's identity, so no
  # storage key is ever used or stored.
  backend "azurerm" {
    container_name   = "tfstate"
    use_azuread_auth = true
  }
}

provider "azurerm" {
  features {}

  # The subscription comes from the ARM_SUBSCRIPTION_ID environment variable,
  # so no ID is written in this repository.

  # The pipeline identity can only change its own resource groups. It is not
  # allowed to switch Azure services on for the whole subscription, and the
  # bootstrap stack has already done that.
  resource_provider_registrations = "none"
}
