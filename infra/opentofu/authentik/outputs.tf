output "fluxvale_oidc_client_id" {
  description = "FluxVale OIDC client ID"
  value       = authentik_provider_oauth2.fluxvale.client_id
}

output "fluxvale_oidc_client_secret" {
  description = "FluxVale OIDC client secret (store in Bitwarden Secrets Manager)"
  value       = authentik_provider_oauth2.fluxvale.client_secret
  sensitive   = true
}

output "fluxvale_oidc_discovery_url" {
  description = "OIDC discovery URL for FluxVale"
  value       = "${var.authentik_url}/application/o/${authentik_application.fluxvale.slug}/.well-known/openid-configuration"
}
