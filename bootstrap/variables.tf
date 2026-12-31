variable "subscription_id" {
  description = "Your personal Azure subscription ID. Find it with: az account show --query id -o tsv"
  type        = string
}

variable "tenant_id" {
  description = "The tenant that subscription belongs to. Find it with: az account show --query tenantId -o tsv"
  type        = string
}

variable "github_owner" {
  description = "Your GitHub username, exactly as it appears in the repository URL."
  type        = string
}

variable "github_repo" {
  description = "The name of the GitHub repository that holds this code."
  type        = string
  default     = "glide-home-infra"
}

variable "github_owner_id" {
  description = "Numeric ID of the GitHub account. It is owner.id at https://api.github.com/repos/OWNER/REPO"
  type        = number
}

variable "github_repo_id" {
  description = "Numeric ID of the GitHub repository. It is the top-level id at https://api.github.com/repos/OWNER/REPO"
  type        = number
}

variable "site_repo" {
  description = "The name of the GitHub repository that holds the site."
  type        = string
  default     = "glide-home"
}

variable "site_repo_id" {
  description = "Numeric ID of the site repository."
  type        = number
}

variable "project" {
  description = "Short name used in every resource name."
  type        = string
  default     = "glidehome"

  validation {
    condition     = can(regex("^[a-z0-9]{3,10}$", var.project))
    error_message = "Use 3 to 10 lowercase letters or digits. It becomes part of a storage account name, which allows nothing else."
  }
}

variable "location" {
  description = "Azure region for everything in this project."
  type        = string
  default     = "eastus2"

  validation {
    condition     = contains(["centralus", "eastus2", "westus2", "westeurope", "eastasia"], var.location)
    error_message = "Pick centralus, eastus2, westus2, westeurope or eastasia. Static Web Apps can only be created in those regions."
  }
}

variable "environments" {
  description = "One resource group, one state file and one GitHub environment per name in this set."
  type        = set(string)
  default     = ["uat", "prod"]
}
