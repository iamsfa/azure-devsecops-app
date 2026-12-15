output "resource_group_name" {
  description = "Name of the Azure Resource Group"
  value       = azurerm_resource_group.main.name
}

output "acr_name" {
  description = "Name of the Azure Container Registry"
  value       = azurerm_container_registry.main.name
}

output "acr_login_server" {
  description = "Login server URL for Azure Container Registry"
  value       = azurerm_container_registry.main.login_server
}

output "container_app_name" {
  description = "Name of the Azure Container App"
  value       = azurerm_container_app.main.name
}

output "container_app_url" {
  description = "Public HTTPS URL of the Azure Container App"
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}"
}

output "managed_identity_principal_id" {
  description = "Principal ID of the User-Assigned Managed Identity for ACR pull"
  value       = azurerm_user_assigned_identity.acr_pull.principal_id
}
