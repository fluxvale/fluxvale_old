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

  environments = {
    production = {
      name_suffix   = "Production"
      postmark_host = "smtp.postmarkapp.com"
      postmark_port = 2525
      postmark_user = var.postmark_api_key_production
      postmark_pass = var.postmark_api_key_production
      sender_email  = var.postmark_sender_email_production
    }
    staging = {
      name_suffix   = "Staging"
      postmark_host = "smtp.postmarkapp.com"
      postmark_port = 2525
      postmark_user = var.postmark_api_key_staging
      postmark_pass = var.postmark_api_key_staging
      sender_email  = var.postmark_sender_email_staging
    }
  }

  password_backends = [
    "authentik.core.auth.InbuiltBackend",
  ]
}

resource "authentik_group" "admins" {
  name         = "admins"
  is_superuser = true
}

resource "authentik_group" "customers" {
  name         = "customers"
  is_superuser = false
}

resource "authentik_stage_prompt_field" "email" {
  name      = "email-field"
  label     = "Email"
  field_key = "email"
  type      = "email"
  required  = true
  order     = 0
}

resource "authentik_stage_prompt_field" "username" {
  name      = "username-field"
  label     = "Username"
  field_key = "username"
  type      = "text"
  required  = true
  order     = 1
}

resource "authentik_stage_prompt_field" "name" {
  name      = "name-field"
  label     = "Full Name"
  field_key = "name"
  type      = "text"
  required  = false
  order     = 2
}

resource "authentik_stage_prompt_field" "password" {
  name      = "password-field"
  label     = "Password"
  field_key = "password"
  type      = "password"
  required  = true
  order     = 3
}

resource "authentik_stage_prompt_field" "password-repeat" {
  name      = "password-repeat-field"
  label     = "Confirm Password"
  field_key = "password_repeat"
  type      = "password"
  required  = true
  order     = 4
}

resource "authentik_flow" "enrollment" {
  for_each = local.environments

  name        = "${each.value.name_suffix} Enrollment"
  slug        = "fluxvale-${each.key}-enrollment"
  title       = "Sign Up — FluxVale ${each.value.name_suffix}"
  designation = "enrollment"
  background  = var.authentik_flow_background_url
}

resource "authentik_flow" "authentication" {
  for_each = local.environments

  name        = "${each.value.name_suffix} Authentication"
  slug        = "fluxvale-${each.key}-authentication"
  title       = "Log In — FluxVale ${each.value.name_suffix}"
  designation = "authentication"
  background  = var.authentik_flow_background_url
}

resource "authentik_flow" "recovery" {
  for_each = local.environments

  name        = "${each.value.name_suffix} Password Recovery"
  slug        = "fluxvale-${each.key}-recovery"
  title       = "Reset Password — FluxVale ${each.value.name_suffix}"
  designation = "recovery"
  background  = var.authentik_flow_background_url
}

resource "authentik_flow" "email-verification" {
  for_each = local.environments

  name        = "${each.value.name_suffix} Email Verification"
  slug        = "fluxvale-${each.key}-email-verification"
  title       = "Verify Email — FluxVale ${each.value.name_suffix}"
  designation = "stage_configuration"
  background  = var.authentik_flow_background_url
}

resource "authentik_stage_prompt" "enrollment-prompt" {
  for_each = local.environments

  name = "${each.value.name_suffix} Enrollment Prompt"
  fields = [
    authentik_stage_prompt_field.email.id,
    authentik_stage_prompt_field.username.id,
    authentik_stage_prompt_field.name.id,
    authentik_stage_prompt_field.password.id,
    authentik_stage_prompt_field.password-repeat.id,
  ]
}

resource "authentik_stage_user_write" "enrollment-write" {
  for_each = local.environments

  name                     = "${each.value.name_suffix} Enrollment User Write"
  create_users_as_inactive = true
  user_creation_mode       = "create_when_required"
  create_users_group       = authentik_group.customers.id
  user_type                = "external"
}

resource "authentik_stage_email" "enrollment-verify" {
  for_each = local.environments

  name                     = "${each.value.name_suffix} Enrollment Email Verification"
  use_global_settings      = false
  host                     = each.value.postmark_host
  port                     = each.value.postmark_port
  username                 = each.value.postmark_user
  password                 = each.value.postmark_pass
  use_tls                  = true
  from_address             = each.value.sender_email
  subject                  = "FluxVale — Verify Your Email"
  template                 = "email/account_confirmation.html"
  activate_user_on_success = true
}

resource "authentik_flow_stage_binding" "enrollment-prompt" {
  for_each = local.environments

  target = authentik_flow.enrollment[each.key].uuid
  stage  = authentik_stage_prompt.enrollment-prompt[each.key].id
  order  = 0
}

resource "authentik_flow_stage_binding" "enrollment-write" {
  for_each = local.environments

  target = authentik_flow.enrollment[each.key].uuid
  stage  = authentik_stage_user_write.enrollment-write[each.key].id
  order  = 10
}

resource "authentik_flow_stage_binding" "enrollment-email" {
  for_each = local.environments

  target = authentik_flow.enrollment[each.key].uuid
  stage  = authentik_stage_email.enrollment-verify[each.key].id
  order  = 20
}

resource "authentik_stage_identification" "login-identification" {
  for_each = local.environments

  name                = "${each.value.name_suffix} Login Identification"
  user_fields         = ["email"]
  pretend_user_exists = true
  password_stage      = authentik_stage_password.login-password[each.key].id
  enrollment_flow     = authentik_flow.enrollment[each.key].uuid
  recovery_flow       = authentik_flow.recovery[each.key].uuid
}

resource "authentik_stage_password" "login-password" {
  for_each = local.environments

  name     = "${each.value.name_suffix} Login Password"
  backends = local.password_backends
}

resource "authentik_stage_user_login" "login-session" {
  for_each = local.environments

  name                     = "${each.value.name_suffix} Login Session"
  session_duration         = "days=7"
  remember_me_offset       = "days=30"
  terminate_other_sessions = true
}

resource "authentik_flow_stage_binding" "login-identification" {
  for_each = local.environments

  target = authentik_flow.authentication[each.key].uuid
  stage  = authentik_stage_identification.login-identification[each.key].id
  order  = 0
}

resource "authentik_flow_stage_binding" "login-session" {
  for_each = local.environments

  target = authentik_flow.authentication[each.key].uuid
  stage  = authentik_stage_user_login.login-session[each.key].id
  order  = 10
}

resource "authentik_stage_identification" "recovery-identification" {
  for_each = local.environments

  name                = "${each.value.name_suffix} Recovery Identification"
  user_fields         = ["email"]
  pretend_user_exists = true
}

resource "authentik_stage_email" "recovery-email" {
  for_each = local.environments

  name                = "${each.value.name_suffix} Recovery Email"
  use_global_settings = false
  host                = each.value.postmark_host
  port                = each.value.postmark_port
  username            = each.value.postmark_user
  password            = each.value.postmark_pass
  use_tls             = true
  from_address        = each.value.sender_email
  subject             = "FluxVale — Reset Your Password"
  template            = "email/password_reset.html"
}

resource "authentik_stage_prompt" "recovery-password-prompt" {
  for_each = local.environments

  name = "${each.value.name_suffix} Recovery Password Prompt"
  fields = [
    authentik_stage_prompt_field.password.id,
    authentik_stage_prompt_field.password-repeat.id,
  ]
}

resource "authentik_stage_user_write" "recovery-write" {
  for_each = local.environments

  name                     = "${each.value.name_suffix} Recovery User Write"
  user_creation_mode       = "never_create"
  create_users_as_inactive = false
}

resource "authentik_flow_stage_binding" "recovery-identification" {
  for_each = local.environments

  target = authentik_flow.recovery[each.key].uuid
  stage  = authentik_stage_identification.recovery-identification[each.key].id
  order  = 0
}

resource "authentik_flow_stage_binding" "recovery-email" {
  for_each = local.environments

  target = authentik_flow.recovery[each.key].uuid
  stage  = authentik_stage_email.recovery-email[each.key].id
  order  = 10
}

resource "authentik_flow_stage_binding" "recovery-password-prompt" {
  for_each = local.environments

  target = authentik_flow.recovery[each.key].uuid
  stage  = authentik_stage_prompt.recovery-password-prompt[each.key].id
  order  = 20
}

resource "authentik_flow_stage_binding" "recovery-write" {
  for_each = local.environments

  target = authentik_flow.recovery[each.key].uuid
  stage  = authentik_stage_user_write.recovery-write[each.key].id
  order  = 30
}

resource "authentik_stage_email" "email-verification-send" {
  for_each = local.environments

  name                     = "${each.value.name_suffix} Email Verification Send"
  use_global_settings      = false
  host                     = each.value.postmark_host
  port                     = each.value.postmark_port
  username                 = each.value.postmark_user
  password                 = each.value.postmark_pass
  use_tls                  = true
  from_address             = each.value.sender_email
  subject                  = "FluxVale — Verify Your Email"
  template                 = "email/account_confirmation.html"
  activate_user_on_success = true
}

resource "authentik_flow_stage_binding" "email-verification-send" {
  for_each = local.environments

  target = authentik_flow.email-verification[each.key].uuid
  stage  = authentik_stage_email.email-verification-send[each.key].id
  order  = 0
}

resource "authentik_provider_oauth2" "fluxvale-production" {
  name                = "FluxVale Production"
  client_id           = "fluxvale-production"
  authorization_flow  = data.authentik_flow.default-authorization-flow.id
  invalidation_flow   = data.authentik_flow.default-invalidation-flow.id
  authentication_flow = authentik_flow.authentication["production"].uuid
  client_type         = "confidential"
  signing_key         = data.authentik_certificate_key_pair.self-signed.id

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://www.fluxvale.com/auth/user/authentik/callback"
    },
    {
      matching_mode     = "strict"
      redirect_uri_type = "logout"
      url               = "https://www.fluxvale.com/"
    },
  ]

  property_mappings = local.oidc_scopes
}

resource "authentik_provider_oauth2" "fluxvale-staging" {
  name                = "FluxVale Staging"
  client_id           = "fluxvale-staging"
  authorization_flow  = data.authentik_flow.default-authorization-flow.id
  invalidation_flow   = data.authentik_flow.default-invalidation-flow.id
  authentication_flow = authentik_flow.authentication["staging"].uuid
  client_type         = "confidential"
  signing_key         = data.authentik_certificate_key_pair.self-signed.id

  allowed_redirect_uris = [
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "https://staging.fluxvale.com/auth/user/authentik/callback"
    },
    {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = "http://localhost:4000/auth/user/authentik/callback"
    },
    {
      matching_mode     = "strict"
      redirect_uri_type = "logout"
      url               = "https://staging.fluxvale.com/"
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

# ---------------------------------------------------------------------------
# Branding (fluxvale-0vj.10)
# A domain-scoped Brand for id.fluxvale.com so the Authentik login/recovery/
# enrollment pages render with FluxVale styling instead of the stock Authentik
# theme. The default (fallback) brand is left untouched; this more-specific
# domain match takes precedence for the production host.
#
# Logo + favicon point at the brand mark hosted on the web app
# (apps/web/public/favicon.svg). They must be reachable before this is applied.
#
# NOTE: the authentik_brand resource exposes title/logo/favicon + flow routing
# only — there is no custom-CSS field, so recoloring Authentik's primary to the
# amber brand requires custom flow templates (a separate, deeper task).
# ---------------------------------------------------------------------------
resource "authentik_brand" "fluxvale" {
  domain                           = var.authentik_brand_domain
  branding_title                   = "FluxVale"
  branding_logo                    = var.authentik_brand_logo_url
  branding_favicon                 = var.authentik_brand_logo_url
  branding_default_flow_background = var.authentik_flow_background_url

  # FluxVale amber accent. Authentik's flow CSS defines the PatternFly (PF4)
  # primary palette at :root with a blue value; overriding at :root ties on
  # specificity and loses on source order, so we use the higher-specificity
  # `html:root` selector to win, and override the FULL PF4 primary + active
  # palette (the flow UI uses --dark-100 most). A dark-mode block matches the
  # lighter amber so dark theme stays on-brand. CSS variables inherit through
  # Authentik's Lit shadow DOM; class selectors can't reach it.
  # chomp() drops the heredoc's trailing newline to match Authentik's stored
  # format and avoid a perpetual plan diff.
  branding_custom_css = chomp(<<-EOT
    html:root {
      --pf-global--primary-color--100: oklch(60% 0.17 50);
      --pf-global--primary-color--200: oklch(52% 0.15 48);
      --pf-global--primary-color--300: oklch(60% 0.17 50);
      --pf-global--primary-color--light-100: oklch(72% 0.17 55);
      --pf-global--primary-color--dark-100: oklch(60% 0.17 50);
      --pf-global--active-color--100: oklch(60% 0.17 50);
      --pf-global--active-color--300: oklch(52% 0.15 48);
      --pf-global--active-color--400: oklch(52% 0.15 48);
      --pf-global--link--Color: oklch(60% 0.17 50);
      --pf-global--link--Color--hover: oklch(52% 0.15 48);
      --pf-global--link--Color--light: oklch(72% 0.17 55);
      --pf-global--link--Color--light--hover: oklch(60% 0.17 50);
      --pf-global--link--Color--dark: oklch(60% 0.17 50);
      --pf-global--link--Color--dark--hover: oklch(52% 0.15 48);
      --pf-global--link--Color--visited: oklch(52% 0.15 48);
    }
    html:root[data-theme="dark"] {
      --pf-global--primary-color--100: oklch(72% 0.17 55);
      --pf-global--primary-color--300: oklch(72% 0.17 55);
      --pf-global--primary-color--light-100: oklch(78% 0.15 58);
      --pf-global--primary-color--dark-100: oklch(72% 0.17 55);
      --pf-global--link--Color: oklch(72% 0.17 55);
      --pf-global--link--Color--hover: oklch(78% 0.15 58);
      --pf-global--link--Color--light: oklch(78% 0.15 58);
      --pf-global--link--Color--dark: oklch(72% 0.17 55);
    }
  EOT
  )
}
