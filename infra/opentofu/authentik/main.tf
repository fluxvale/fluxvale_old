data "authentik_flow" "default-authorization-flow" {
  slug = "default-provider-authorization-implicit-consent"
}

data "authentik_flow" "default-invalidation-flow" {
  slug = "default-invalidation-flow"
}

resource "authentik_provider_oauth2" "fluxvale" {
  name               = "FluxVale"
  client_id          = "fluxvale"
  authorization_flow = data.authentik_flow.default-authorization-flow.id
  invalidation_flow  = data.authentik_flow.default-invalidation-flow.id
  client_type        = "confidential"
  signing_key        = "authentik Self-signed Certificate"

  allowed_redirect_uris = [
    {
      matching_mode = "strict"
      url           = "https://fluxvale.com/api/auth/callback"
    },
    {
      matching_mode = "strict"
      url           = "https://staging.fluxvale.com/api/auth/callback"
    },
    {
      matching_mode = "strict"
      url           = "http://localhost:4000/api/auth/callback"
    },
  ]

  property_mappings = [
    "openid",
    "email",
    "profile",
    "offline_access",
  ]
}

resource "authentik_application" "fluxvale" {
  name              = "FluxVale"
  slug              = "fluxvale"
  protocol_provider = authentik_provider_oauth2.fluxvale.id
}
