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

- [ ] Login page at `id.fluxvale.com` shows FluxVale logo
- [ ] Colors match FluxVale brand
- [ ] Title/heading shows FluxVale copy

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
