data "authentik_flow" "default-authorization-flow" {
  slug = "default-provider-authorization-implicit-consent"
}

data "authentik_flow" "default-invalidation-flow" {
  slug = "default-invalidation-flow"
}

data "authentik_certificate_key_pair" "self-signed" {
  name = "authentik Self-signed Certificate"
}

data "authentik_property_mapping_provider_scope" "openid" {
  managed = "goauthentik.io/providers/oauth2/scope-openid"
}

data "authentik_property_mapping_provider_scope" "email" {
  managed = "goauthentik.io/providers/oauth2/scope-email"
}

data "authentik_property_mapping_provider_scope" "profile" {
  managed = "goauthentik.io/providers/oauth2/scope-profile"
}

data "authentik_property_mapping_provider_scope" "offline_access" {
  managed = "goauthentik.io/providers/oauth2/scope-offline_access"
}

locals {
  oidc_scopes = [
    data.authentik_property_mapping_provider_scope.openid.id,
    data.authentik_property_mapping_provider_scope.email.id,
    data.authentik_property_mapping_provider_scope.profile.id,
    data.authentik_property_mapping_provider_scope.offline_access.id,
  ]
}

resource "authentik_provider_oauth2" "fluxvale-production" {
  name               = "FluxVale Production"
  client_id          = "fluxvale-production"
  authorization_flow = data.authentik_flow.default-authorization-flow.id
  invalidation_flow  = data.authentik_flow.default-invalidation-flow.id
  client_type        = "confidential"
  signing_key        = data.authentik_certificate_key_pair.self-signed.id

  allowed_redirect_uris = [
    {
      matching_mode = "strict"
      url           = "https://fluxvale.com/api/auth/callback"
    },
  ]

  property_mappings = local.oidc_scopes
}

resource "authentik_provider_oauth2" "fluxvale-staging" {
  name               = "FluxVale Staging"
  client_id          = "fluxvale-staging"
  authorization_flow = data.authentik_flow.default-authorization-flow.id
  invalidation_flow  = data.authentik_flow.default-invalidation-flow.id
  client_type        = "confidential"
  signing_key        = data.authentik_certificate_key_pair.self-signed.id

  allowed_redirect_uris = [
    {
      matching_mode = "strict"
      url           = "https://staging.fluxvale.com/api/auth/callback"
    },
    {
      matching_mode = "strict"
      url           = "http://localhost:4000/api/auth/callback"
    },
  ]

  property_mappings = local.oidc_scopes
}

resource "authentik_application" "fluxvale-production" {
  name              = "FluxVale Production"
  slug              = "fluxvale-production"
  protocol_provider = authentik_provider_oauth2.fluxvale-production.id
}

resource "authentik_application" "fluxvale-staging" {
  name              = "FluxVale Staging"
  slug              = "fluxvale-staging"
  protocol_provider = authentik_provider_oauth2.fluxvale-staging.id
}
