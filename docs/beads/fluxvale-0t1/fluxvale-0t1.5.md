# fluxvale-0t1.5 — Seed + verify: non-media app #5 (per selection)

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`

## Goal
Add a fifth, non-media app to ensure lineup diversity and verify it deploys + runs on staging.

## Context
After selection (`0t1.1`). First four candidates are media servers; this adds a non-media app (e.g. a DB-free utility / password manager) per the selection doc. Exact app finalized in `0t1.1`.

## Scope
- Add App + AppVersion to `catalog_data.yaml`; `configurable_env_vars` if needed.
- Deploy + verify on staging (running, subdomain reachable, lifecycle).
- Flag any unsupported deployer feature this app needs (multi-port, alt mount path).

## Validation
- Catalog UI shows the app; pod `running`; subdomain serves; lifecycle works.

## References
- Selection `0t1.1`; siblings `0t1.{2,3,4}`.

## Completion
- [ ] _to be filled on completion_
