# Everything one environment contains. The root configuration calls this module
# once, and the values it passes in decide whether the result is uat or prod.

locals {
  name_suffix = "${var.project}-${var.environment}"
}

# The website for this environment.
resource "azurerm_static_web_app" "site" {
  name                = "swa-${local.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku_tier            = var.site_sku
  sku_size            = var.site_sku
  tags                = var.tags
}

# ---------------------------------------------------------------------------
# Optional: an API host. Off unless enable_api = true.
# count = 0 means the resource is not created; count = 1 means one copy,
# which is then addressed as [0].
# ---------------------------------------------------------------------------

# The identity the API runs as. It can be given roles later (for example to read
# a storage account) so the app never needs a connection string or password.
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
  sku_name            = "F1" # the free tier
  tags                = var.tags
}

resource "azurerm_linux_web_app" "api" {
  count = var.enable_api ? 1 : 0

  # Web app names are unique across all of Azure. If this one is taken, change the project name.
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
    always_on = false # the free tier cannot keep an app always on
  }
}
