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

# Created by bootstrap.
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
