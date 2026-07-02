# fluxvale-0t1 — Phase 2: MVP App Catalog (3-5 dogfood apps)

**Type:** epic · **Priority:** P1 · **Status:** OPEN (blocked on `fluxvale-i2q`)
**Parent:** — · **Children:** 7 (`0t1.1`–`0t1.7`)

## Goal
Ship a launch catalog of 3-5 working dogfood apps, validating the full create → deploy → subdomain → lifecycle flow end-to-end on staging.

## Context — most plumbing already exists
Research confirmed the Catalog domain, seed pipeline, catalog-only Pod creation, browse UI, and the full K8s deploy/stop/start/destroy lifecycle are **already built** (epics `fluxvale-435`, `fluxvale-br3`, `fluxvale-q6q`, `fluxvale-1pc`). Only **Kavita** is seeded today. This epic is therefore primarily **catalog content** — selecting, seeding, and verifying 4 more apps — not new infrastructure.

### Deployer constraints (must respect when selecting apps)
From `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` + `clients/k8s/resources/*`:
- Single HTTP container port (one Service fronting port 80 → one container port)
- PVC mounted at `/data` only (hardcoded)
- Single Deployment; no TCP/UDP; no multi-service apps

## Decisions
- Prefer **zero-config** apps (no required env vars) to avoid depending on the schema-driven env form (`fluxvale-1pc.3`, still Planning).
- Lineup must be diverse (not all media); app #5 is deliberately a non-media app.

## Sub-task Breakdown
| Issue | Task | Priority | Deps |
|------|------|----------|------|
| `0t1.1` | App selection + deployer-compatibility criteria | P1 | — |
| `0t1.2` | Seed + verify: Audiobookshelf | P1 | `.1` |
| `0t1.3` | Seed + verify: Jellyfin | P1 | `.1` |
| `0t1.4` | Seed + verify: Komga | P1 | `.1` |
| `0t1.5` | Seed + verify: non-media app #5 (per selection) | P1 | `.1` |
| `0t1.6` | Catalog UX polish: icons, screenshots, search/filter | P2 | `.2`–`.5` |
| `0t1.7` | Closeout: full catalog E2E on staging + docs | P2 | `.1`–`.6` |

## Dependency graph
```
.1 ─┬─> .2 ─┐
    ├─> .3 ─┼─> .6 ─┐
    ├─> .4 ─┤       ├─> .7
    └─> .5 ─┘       │
    .1 ─────────────┘
```

## Validation (epic-level)
All 5 apps run concurrently on staging; create/deploy/start/stop/destroy verified for each; subdomains serve the app over HTTPS. Meets the launch definition's "3-5 working dogfood apps".

## References
- Blocked on `fluxvale-i2q` (Networking/DNS). Subdomain assignment (`i2q.1`–`.3`) is done, so per-app work can proceed while custom domains (`i2q.4`–`.6`) remain.
- Seed pipeline: `apps/platform/priv/repo/seeds/{catalog_data.ex,catalog_data.yaml}`
- Catalog UI: `apps/web/src/pages/catalog/`
