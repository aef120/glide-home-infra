variable "project" {
  description = "Short project name used in resource names."
  type        = string
}

variable "environment" {
  description = "Environment name, for example uat or prod."
  type        = string
}

variable "resource_group_name" {
  description = "The existing resource group this environment is built in."
  type        = string
}

variable "location" {
  description = "Azure region for the resources."
  type        = string
}

variable "site_sku" {
  description = "Static Web Apps plan. Free costs nothing."
  type        = string
  default     = "Free"

  validation {
    condition     = contains(["Free", "Standard"], var.site_sku)
    error_message = "site_sku must be Free or Standard."
  }
}

variable "enable_api" {
  description = "Also create a free App Service web app with its own managed identity."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags put on every resource."
  type        = map(string)
  default     = {}
}
