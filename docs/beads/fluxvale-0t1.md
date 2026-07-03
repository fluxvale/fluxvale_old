# fluxvale-0t1 — Phase 2: MVP App Catalog (dogfood apps)

**Type:** epic · **Priority:** P1 · **Status:** OPEN (blocked on `fluxvale-i2q`)
**Parent:** — · **Children:** 5 active (`0t1.1`–`.4`, `.6`, `.7`); `0t1.5` CLOSED

## Goal
Ship a launch catalog of working dogfood apps, validating the full create → deploy → subdomain → lifecycle flow end-to-end on staging.

## Context — most plumbing already exists
The Catalog domain, seed pipeline, catalog-only Pod creation, browse UI, and full K8s lifecycle are already built (epics `435`, `br3`, `q6q`, `1pc`). Only **Kavita** is seeded today. This epic is mostly catalog content plus one deployer enabler.

### Deployer constraints
Single HTTP port; PVC mounted at `/data` only (hardcoded); single Deployment.

## Lineup (confirmed)
**Kavita** (seeded) + **SilverBullet** + **PocketID** — 3 apps, meets the "3-5" minimum. Media apps (Jellyfin/Komga/Audiobookshelf) dropped — no video-hosting interest / redundant with Kavita.

## Sub-task Breakdown
| Issue | Task | Priority | Deps |
|------|------|----------|------|
| `0t1.1` | App selection + deployer-compatibility criteria | P1 | — |
| `0t1.2` | Deployer enabler: per-app mount-path + command/args override | P1 | `.1` |
| `0t1.3` | Seed + verify: SilverBullet (needs `.2`) | P1 | `.1`, `.2` |
| `0t1.4` | Seed + verify: PocketID | P1 | `.1` |
| `0t1.6` | Catalog UX polish | P2 | `.3`, `.4` |
| `0t1.7` | Closeout: full catalog E2E on staging + docs | P2 | `.1`–`.4`, `.6` |
| ~~`0t1.5`~~ | ~~non-media app #5~~ — CLOSED (3 apps is enough) | — | — |

## Dependency graph
```
.1 ─┬─> .2 ─┬─> .3 ──┐
    └─> .4 ─┴────────┼─> .6 ─┐
    .1 ──────────────┘       ├─> .7
    .2 ──────────────────────┘
```

## Notes
- SilverBullet's auth is `SB_USER=user:pass` — ideal showcase for credential bootstrapping (`fluxvale-q1b`, now launch-scoped).
- PocketID is the foundation for future Managed SSO (`fluxvale-y37`).

## Validation (epic-level)
Kavita + SilverBullet + PocketID all run on staging; create/deploy/start/stop/destroy verified; subdomains serve over HTTPS. Meets "3-5 working dogfood apps".

## References
- Subdomain assignment (`i2q.1`–`.3`) done; custom domains (`i2q.4`–`.6`) remain.
- Seed pipeline: `apps/platform/priv/repo/seeds/{catalog_data.ex,catalog_data.yaml}`
- Catalog UI: `apps/web/src/pages/catalog/`
