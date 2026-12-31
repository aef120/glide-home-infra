# Bootstrap: the things that must exist before a pipeline can run Terraform.
#
#   1. A storage account to keep state in.
#   2. A resource group for each environment.
#   3. An identity for the pipeline, trusted through GitHub OIDC (no password),
#      with only the roles it needs.
#
# A person runs this stack once, by hand. The pipeline runs everything else.

# Reads who is running Terraform right now. Used below to give you access to the state.
data "azurerm_client_config" "current" {}

locals {
  tags = {
    project    = var.project
    managed_by = "terraform"
    stack      = "bootstrap"
  }

  # GitHub tells Azure which repository a job came from in the token's "subject".
  # Older repositories are named by name; repositories created after July 15, 2026
  # are named by name and permanent ID. Both forms are registered so either works.
  subject_by_name = "repo:${var.github_owner}/${var.github_repo}"
  subject_by_id   = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"

  # Which jobs may sign in: pull requests (to run plan) and each environment (to run apply).
  claims = merge(
    { "pull-request" = "pull_request" },
    { for env in var.environments : env => "environment:${env}" },
  )

  federated_subjects = merge(
    { for name, claim in local.claims : "${name}-by-name" => "${local.subject_by_name}:${claim}" },
    { for name, claim in local.claims : "${name}-by-id" => "${local.subject_by_id}:${claim}" },
  )
}

# ---------------------------------------------------------------------------
# 1. Where state lives
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "platform" {
  name     = "rg-${var.project}-platform"
  location = var.location
  tags     = local.tags
}

# Storage account names must be unique across all of Azure, so a random suffix is added.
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

  # Keeps earlier versions of each state file, so a damaged state can be rolled back.
  blob_properties {
    versioning_enabled = true
  }
}

resource "azurerm_storage_container" "state" {
  name               = "tfstate"
  storage_account_id = azurerm_storage_account.state.id
}

# ---------------------------------------------------------------------------
# 2. One resource group per environment
# ---------------------------------------------------------------------------

# for_each makes one copy of this block per name in var.environments.
# Inside the block, each.key is that name ("uat", "prod").
resource "azurerm_resource_group" "env" {
  for_each = var.environments

  name     = "rg-${var.project}-${each.key}"
  location = var.location
  tags     = merge(local.tags, { environment = each.key })
}

# ---------------------------------------------------------------------------
# 3. The pipeline's identity
# ---------------------------------------------------------------------------

# A user-assigned managed identity. GitHub Actions signs in as this identity.
resource "azurerm_user_assigned_identity" "deploy" {
  name                = "id-${var.project}-deploy"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  tags                = local.tags
}

# The trust. Each one says: accept a token from GitHub when its subject is exactly this.
# Nothing secret is created or stored anywhere.
resource "azurerm_federated_identity_credential" "github" {
  for_each = local.federated_subjects

  name                      = "github-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.deploy.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = each.value
}

# What the identity may do: change things inside each environment's resource group...
resource "azurerm_role_assignment" "deploy_environment" {
  for_each = azurerm_resource_group.env

  scope                = each.value.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.deploy.principal_id
  principal_type       = "ServicePrincipal"
}

# ...and read and write state files. Nothing else in the subscription.
resource "azurerm_role_assignment" "deploy_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.deploy.principal_id
  principal_type       = "ServicePrincipal"
}

# You get the same access to state, so you can run plan from your own machine.
# Being Owner of a subscription does not include reading blob contents.
resource "azurerm_role_assignment" "you_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
