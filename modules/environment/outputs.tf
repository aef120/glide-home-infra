output "site_name" {
  description = "Name of the static web app."
  value       = azurerm_static_web_app.site.name
}

output "site_hostname" {
  description = "Hostname Azure gave the static web app."
  value       = azurerm_static_web_app.site.default_host_name
}

output "api_hostname" {
  description = "Hostname of the API web app, or null when enable_api is false."
  value       = one(azurerm_linux_web_app.api[*].default_hostname)
}
