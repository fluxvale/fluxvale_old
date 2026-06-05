# beads Task: 0vj.9 — Authentik Terraform Provider Setup + SMTP

## Goal

Add the Authentik Terraform provider to the infra stack and configure Postmark SMTP for verification/password-reset emails.

## Context

This is the foundation for all subsequent Authentik configuration tasks (0vj.12, 0vj.11, 0vj.10). Without the provider wired up and SMTP working, nothing else can be applied.

The Authentik instance is already running at `id.fluxvale.com` (0vj.1). We need the Terraform provider authenticated against it, and SMTP configured so Authentik can send emails.

## Decisions

- **Provider**: [goauthentik/authentik](https://registry.terraform.io/providers/goauthentik/authentik/latest) Terraform provider
- **Auth**: Use an Authentik bootstrap token (generated from admin UI or API) stored as a Terraform variable
- **SMTP**: Postmark (same provider as Phoenix). SMTP credentials stored as Terraform variables, sourced from Bitwarden Secrets Manager via fnox.
- **Location**: New OpenTofu module under `infra/opentofu/authentik/` — separate from the cluster provisioning to keep concerns isolated.

## Steps

1. Create `infra/opentofu/authentik/` directory with provider config, backend config, and versions.tf
2. Add Authentik provider with token auth (variable `authentik_token`)
3. Add SMTP configuration resource (Postmark host, port, credentials)
4. Add variables for SMTP credentials (sourced from fnox/BWS)
5. `tofu init`, `tofu plan`, `tofu apply`
6. Verify SMTP by triggering a test email from Authentik

## References

- Parent: `fluxvale-0vj.2`
- Depends on: `fluxvale-0vj.1` (Authentik deployed)
- Blocks: `fluxvale-0vj.12` (OIDC provider), `fluxvale-0vj.11` (flows + groups), `fluxvale-0vj.10` (branding)
- Authentik Terraform provider: https://registry.terraform.io/providers/goauthentik/authentik/latest
- Postmark SMTP settings: https://postmarkapp.com/support/article/1008-what-are-the-outgoing-smtp-settings-for-postmark

## Validation

- [ ] Authentik Terraform provider configured and `tofu init` succeeds
- [ ] `tofu apply` completes without errors
- [ ] SMTP configured — test email sends successfully from Authentik
- [ ] Provider auth uses token from secrets manager (not hardcoded)

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
