output "fluxvale_production_oidc_client_id" {
  description = "FluxVale Production OIDC client ID"
  value       = authentik_provider_oauth2.fluxvale-production.client_id
}

output "fluxvale_production_oidc_client_secret" {
  description = "FluxVale Production OIDC client secret (store in Bitwarden Secrets Manager)"
  value       = authentik_provider_oauth2.fluxvale-production.client_secret
  sensitive   = true
}

output "fluxvale_production_oidc_discovery_url" {
  description = "OIDC discovery URL for FluxVale Production"
  value       = "${var.authentik_url}/application/o/${authentik_application.fluxvale-production.slug}/.well-known/openid-configuration"
}

output "fluxvale_staging_oidc_client_id" {
  description = "FluxVale Staging OIDC client ID"
  value       = authentik_provider_oauth2.fluxvale-staging.client_id
}

output "fluxvale_staging_oidc_client_secret" {
  description = "FluxVale Staging OIDC client secret (store in Bitwarden Secrets Manager)"
  value       = authentik_provider_oauth2.fluxvale-staging.client_secret
  sensitive   = true
}

output "fluxvale_staging_oidc_discovery_url" {
  description = "OIDC discovery URL for FluxVale Staging"
  value       = "${var.authentik_url}/application/o/${authentik_application.fluxvale-staging.slug}/.well-known/openid-configuration"
}
