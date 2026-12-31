locals {
  tags = merge(
    {
      project     = var.project
      environment = var.environment
      managed_by  = "terraform"
    },
    var.extra_tags,
  )
}

# The resource group already exists: the bootstrap stack made one per environment.
# A data block reads something Terraform did not create here. It never changes it.
data "azurerm_resource_group" "env" {
  name = "rg-${var.project}-${var.environment}"
}

module "environment" {
  source = "../modules/environment"

  project             = var.project
  environment         = var.environment
  resource_group_name = data.azurerm_resource_group.env.name
  location            = data.azurerm_resource_group.env.location
  site_sku            = var.site_sku
  enable_api          = var.enable_api
  tags                = local.tags
}
