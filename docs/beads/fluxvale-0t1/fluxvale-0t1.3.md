# fluxvale-0t1.3 — Seed + verify: Jellyfin

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`

## Goal
Add Jellyfin (heaviest media app in the lineup — a capacity stress test) and verify it deploys + runs on staging.

## Context
After selection (`0t1.1`). Same additive-seed approach as `0t1.2`. Jellyfin's transcoding needs higher resources — set sensible defaults and confirm they fit staging node capacity.

## Scope
- Add App + AppVersion to `catalog_data.yaml` (image/port/resource defaults); `configurable_env_vars` if needed.
- Deploy + verify on staging (running, subdomain reachable, lifecycle).
- Confirm default resource requests fit staging capacity.

## Validation
- Catalog UI shows Jellyfin; pod `running`; subdomain serves; lifecycle works; capacity not exceeded.

## References
- Siblings `0t1.2`, `0t1.4`, `0t1.5`.

## Completion
- [ ] _to be filled on completion_
