locals {
  name_suffix = "${var.project}-${var.environment}"
}

resource "azurerm_static_web_app" "site" {
  name                = "swa-${local.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku_tier            = var.site_sku
  sku_size            = var.site_sku
  tags                = var.tags
}

# Optional API host.

resource "azurerm_user_assigned_identity" "api" {
  count = var.enable_api ? 1 : 0

  name                = "id-${local.name_suffix}-api"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

resource "azurerm_service_plan" "api" {
  count = var.enable_api ? 1 : 0

  name                = "asp-${local.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  os_type             = "Linux"
  sku_name            = "F1"
  tags                = var.tags
}

resource "azurerm_linux_web_app" "api" {
  count = var.enable_api ? 1 : 0

  name                = "app-${local.name_suffix}-api"
  resource_group_name = var.resource_group_name
  location            = var.location
  service_plan_id     = azurerm_service_plan.api[0].id
  https_only          = true
  tags                = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.api[0].id]
  }

  site_config {
    always_on = false
  }
}
