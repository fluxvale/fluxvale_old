# beads Task: 2wf — Bump authentik TF provider to 2026.x

## Goal
Bump the authentik Terraform provider to match the live `2026.5.2` server (was pinned `~> 2025.2.0`), unblocking all `tofu plan`/`apply` in `infra/opentofu/authentik/`. Prerequisite for `fluxvale-0vj.10` (branding).

## Context
The 2026.5 Authentik server upgrade (`fluxvale-crj`) never bumped the TF provider pin. The `2025.2.0` provider couldn't read the server's email stages (`token_expiry` changed from `int32` to a duration string), so every plan/apply in this directory failed.

## Decisions
- Provider pin `~> 2025.2.0` → `~> 2026.5` (resolves to `2026.5.0`).
- Reconcile OAuth2 provider drift exposed by the new provider so the bump applies safely: declare `redirect_uri_type` on each redirect URI and add the `logout` redirect URIs (`https://www.fluxvale.com/`, `https://staging.fluxvale.com/`) that the config predates. Without this, apply would have deleted the logout URIs and broken logout.
- Lockfile (`.terraform.lock.hcl`) is gitignored per repo convention — version resolves from the constraint.

## Validation (live `id.fluxvale.com`)
- `tofu validate` + `tofu fmt -check` pass; `tofu init` clean.
- `tofu apply`: 0 added, 10 changed, 0 destroyed (8 flows gain default `background`; 2 providers reconcile `invalidation_flow` to the current `default-invalidation-flow` UUID).
- Post-apply `tofu plan`: "No changes."
- Logout redirect URIs preserved on both providers (verified via API). Authentik `/-/health/live/` → 200; OIDC discovery → 200 (prod + staging).

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #170
- **Branch:** `2wf-bump-authentik-provider`
- **Outcome:** Authentik TF works again; live reconciled to post-2026.5-upgrade state; branding (`0vj.10`) unblocked.
