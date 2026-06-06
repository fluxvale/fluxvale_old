# beads Task: 0vj.9 — Authentik Terraform Provider Setup

## Goal

Add the Authentik Terraform provider to the infra stack with R2 state backend and API token auth. Foundation for all subsequent Authentik configuration tasks.

## Context

This is the foundation for all subsequent Authentik configuration tasks (0vj.12, 0vj.11, 0vj.10). Without the provider wired up, nothing else can be applied.

The Authentik instance is already running at `id.fluxvale.com` (0vj.1).

## Decisions

- **Provider**: [goauthentik/authentik](https://registry.terraform.io/providers/goauthentik/authentik/latest) Terraform provider
- **Auth**: API token stored in BWS (under `fluxvale-infrastructure` project), fetched via fnox
- **State backend**: Cloudflare R2 (S3-compatible) in a dedicated `fluxvale-infrastructure` bucket. R2 credentials in BWS under `fluxvale-infrastructure` project.
- **SMTP**: NOT configured here. Authentik SMTP is configured per email stage (`authentik_stage_email` resource), not globally. SMTP setup moves to 0vj.11 (User flows + groups).
- **Location**: `infra/opentofu/authentik/` — separate from the local kind cluster provisioning.

## Steps

1. Create `infra/opentofu/authentik/` directory with versions.tf, provider config, variables
2. Configure S3 backend pointing at Cloudflare R2
3. Add Authentik provider with token auth
4. Add R2 and Authentik token secrets to `infra/secrets/fnox.toml`
5. `tofu init`, `tofu plan`, `tofu apply`

## References

- Parent: `fluxvale-0vj.2`
- Depends on: `fluxvale-0vj.1` (Authentik deployed)
- Blocks: `fluxvale-0vj.12` (OIDC provider), `fluxvale-0vj.11` (flows + groups), `fluxvale-0vj.10` (branding)
- Authentik Terraform provider: https://registry.terraform.io/providers/goauthentik/authentik/latest
- Authentik email stage (SMTP config): https://registry.terraform.io/providers/goauthentik/authentik/latest/docs/resources/stage_email

## Validation

- [ ] Authentik Terraform provider configured and `tofu init` succeeds
- [ ] `tofu plan` connects to Authentik API and shows no errors
- [ ] State stored in Cloudflare R2
- [ ] Provider auth uses token from BWS (not hardcoded)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-06
- **Merged via:** PR #119
- **Outcome:** Authentik Terraform provider wired up with R2 state backend. Provider connects to id.fluxvale.com via API token. SMTP scope moved to 0vj.11 since Authentik SMTP is per email stage.
