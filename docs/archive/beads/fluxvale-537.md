# beads Task: 537 — Replace Authentik flow background with a FluxVale-branded background

## Goal
Replace the Authentik stock flow background with one matching FluxVale brand colors.

## Decisions
- Asset: `apps/web/public/flow-background.svg` — SVG using the Flux Stream amber tonal ramp (brand-400 → 600 → 700, matching `.bg-brand-gradient`), shipped via PR #172 + deployed to www.fluxvale.com.
- TF: set `background = var.authentik_flow_background_url` on all 8 FluxVale flows + `branding_default_flow_background` on `authentik_brand.fluxvale`. The `authentik-default` brand is untouched.

## Validation (live id.fluxvale.com)
- `tofu apply`: 0 added, 9 changed, 0 destroyed; post-apply plan = "No changes".
- `core/brands` API + authentication flow report the new background URL; asset reachable (HTTP 200).

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #173 (+ asset PR #172)
- **Branch:** `537-authentik-flow-background`
- **Outcome:** Authentik flow pages (login/recovery/enrollment/email-verification) now render on the FluxVale amber gradient background.
