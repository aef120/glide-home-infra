data "azurerm_client_config" "current" {}

locals {
  tags = {
    project    = var.project
    managed_by = "terraform"
    stack      = "bootstrap"
  }

  # Repositories created after July 15, 2026 use the ID form of the OIDC subject.
  subject_by_name = "repo:${var.github_owner}/${var.github_repo}"
  subject_by_id   = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"

  claims = merge(
    { "pull-request" = "pull_request" },
    { for env in var.environments : env => "environment:${env}" },
  )

  federated_subjects = merge(
    { for name, claim in local.claims : "${name}-by-name" => "${local.subject_by_name}:${claim}" },
    { for name, claim in local.claims : "${name}-by-id" => "${local.subject_by_id}:${claim}" },
  )
}

resource "azurerm_resource_group" "platform" {
  name     = "rg-${var.project}-platform"
  location = var.location
  tags     = local.tags
}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_storage_account" "state" {
  name                            = "st${var.project}tf${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.platform.name
  location                        = azurerm_resource_group.platform.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags

  blob_properties {
    versioning_enabled = true
  }
}

resource "azurerm_storage_container" "state" {
  name               = "tfstate"
  storage_account_id = azurerm_storage_account.state.id
}

resource "azurerm_resource_group" "env" {
  for_each = var.environments

  name     = "rg-${var.project}-${each.key}"
  location = var.location
  tags     = merge(local.tags, { environment = each.key })
}

resource "azurerm_user_assigned_identity" "deploy" {
  name                = "id-${var.project}-deploy"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  tags                = local.tags
}

# Azure rejects parallel writes to one identity, so apply with -parallelism=1.
resource "azurerm_federated_identity_credential" "github" {
  for_each = local.federated_subjects

  name                      = "github-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.deploy.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = each.value
}

resource "azurerm_role_assignment" "deploy_environment" {
  for_each = azurerm_resource_group.env

  scope                = each.value.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.deploy.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "deploy_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.deploy.principal_id
  principal_type       = "ServicePrincipal"
}

# Subscription Owner doesn't include blob data access.
resource "azurerm_role_assignment" "you_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# The app repository deploys the site content as its own identity.
resource "azurerm_user_assigned_identity" "site" {
  name                = "id-${var.project}-site"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "site" {
  for_each = {
    "pull-request" = "pull_request"
    "main"         = "ref:refs/heads/main"
  }

  name                      = "github-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.site.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = "repo:${var.github_owner}@${var.github_owner_id}/${var.site_repo}@${var.site_repo_id}:${each.value}"
}

resource "azurerm_role_definition" "site" {
  name              = "${var.project}-site-deployer"
  scope             = "/subscriptions/${var.subscription_id}"
  assignable_scopes = [for rg in azurerm_resource_group.env : rg.id]

  permissions {
    actions = [
      "Microsoft.Web/staticSites/read",
      "Microsoft.Web/staticSites/listSecrets/action",
    ]
  }
}

resource "azurerm_role_assignment" "site" {
  for_each = azurerm_resource_group.env

  scope              = each.value.id
  role_definition_id = azurerm_role_definition.site.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.site.principal_id
  principal_type     = "ServicePrincipal"
}
