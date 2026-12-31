output "github_variables" {
  description = "Create these four repository variables in GitHub: Settings > Secrets and variables > Actions > Variables."
  value = {
    AZURE_CLIENT_ID         = azurerm_user_assigned_identity.deploy.client_id
    AZURE_TENANT_ID         = var.tenant_id
    AZURE_SUBSCRIPTION_ID   = var.subscription_id
    TFSTATE_STORAGE_ACCOUNT = azurerm_storage_account.state.name
  }
}

output "site_client_id" {
  description = "AZURE_CLIENT_ID for the site repository."
  value       = azurerm_user_assigned_identity.site.client_id
}

output "trusted_github_subjects" {
  description = "The token subjects Azure will accept. If a sign-in fails, compare the subject in the error with this list."
  value       = local.federated_subjects
}

output "environment_resource_groups" {
  description = "The resource group created for each environment."
  value       = { for env, rg in azurerm_resource_group.env : env => rg.name }
}
