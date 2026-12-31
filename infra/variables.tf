variable "project" {
  description = "Short project name. Must match the bootstrap stack."
  type        = string
  default     = "glidehome"
}

variable "environment" {
  description = "Which environment this run builds. Set in environments/<name>.tfvars."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.environment))
    error_message = "Use 2 to 8 lowercase letters or digits, for example uat or prod."
  }
}

variable "site_sku" {
  description = "Static Web Apps plan for this environment."
  type        = string
  default     = "Free"
}

variable "enable_api" {
  description = "Create the optional free API web app in this environment."
  type        = bool
  default     = false
}

variable "extra_tags" {
  description = "Tags added on top of the standard ones."
  type        = map(string)
  default     = {}
}
