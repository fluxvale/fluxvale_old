# beads Task: 0vj.10 — Login Page Branding

## Goal

Brand the Authentik login page with FluxVale styling via Terraform. Logo, colors, copy.

## Context

The Terraform provider is set up (0vj.9). Branding is purely cosmetic and independent of the OIDC provider and flow configuration. It can be done in parallel with 0vj.12 and 0vj.11.

## Decisions

- **Branding via Terraform**: use `authentik_brand` resource for reproducibility
- **Scope**: minimal — logo, primary colors, title/heading text. No custom HTML/CSS templates initially.
- **Default brand**: apply to the default brand so all unauthenticated pages use FluxVale styling.

## Steps

1. Create `authentik_brand` Terraform resource (or customize the default brand)
2. Set FluxVale logo
3. Set primary colors
4. Set title and heading text
5. `tofu plan`, `tofu apply`
6. Verify login page shows FluxVale branding at `https://id.fluxvale.com`

## References

- Parent: `fluxvale-0vj.2`
- Depends on: `fluxvale-0vj.9` (provider must be configured)
- Authentik branding docs: https://docs.goauthentik.io/docs/customize/brands/
- Authentik Terraform brand resource: https://registry.terraform.io/providers/goauthentik/authentik/latest/docs/resources/brand

## Validation

- [x] Login page at `id.fluxvale.com` shows FluxVale logo (confirmed: rendered HTML serves `https://www.fluxvale.com/favicon.svg` as `.branding-logo` + `<link rel="icon">`; `core/brands` API lists the FluxVale brand).
- [ ] Colors match FluxVale brand — **deferred**: the `authentik_brand` resource has no custom-CSS field; amber accent theming needs custom flow templates (separate task).
- [x] Title/heading shows FluxVale copy (`branding_title = "FluxVale"`).

## Decisions (added during implementation)

- **Prerequisite fixed first** (`fluxvale-2wf` / PR #170): the authentik TF provider was pinned `~> 2025.2.0` vs the live `2026.5.2` server — the 2025.2 provider couldn't read the server's email stages (`token_expiry` schema change), blocking all plan/apply. Bumped to `~> 2026.5` and reconciled OAuth2 provider drift (declared `redirect_uri_type` + logout redirect URIs so apply wouldn't delete them and break logout).
- Brand uses the already-hosted mark `https://www.fluxvale.com/favicon.svg` for both logo + favicon (no new asset / no deploy ordering).
- Domain-scoped brand for `id.fluxvale.com` (more-specific than the `authentik-default` fallback); default brand untouched.

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #171
- **Branch:** `0vj.10-authentik-branding`
- **Outcome:** Authentik login/recovery/enrollment pages on `id.fluxvale.com` now show the FluxVale title + logo/favicon (amber Flux Stream mark). Applied via `tofu apply` (1 added, 0 changed, 0 destroyed; post-apply plan = no drift). Amber accent-color theming deferred to custom flow templates.
