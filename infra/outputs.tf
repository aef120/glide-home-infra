output "site_url" {
  description = "Where this environment's site is served."
  value       = "https://${module.environment.site_hostname}"
}

output "api_url" {
  description = "Where this environment's API is served, or null when it is switched off."
  value       = module.environment.api_hostname == null ? null : "https://${module.environment.api_hostname}"
}
