# fluxvale-0t1.4 — Seed + verify: PocketID

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`

## Goal
Add PocketID (passkey OIDC provider) to the catalog and verify it deploys + runs on staging.

## Context
After selection (`0t1.1`). Port 1411, data in `/data` (SQLite + keys + assets) — **perfect deployer fit, no enabler needed**. Foundation for the future Managed SSO feature (`fluxvale-y37`).

## Scope
- Add App + AppVersion to `catalog_data.yaml` (image/port/resource defaults); `configurable_env_vars` as needed (e.g. `PUBLIC_APP_URL`, DB type).
- Deploy + verify on staging (running, subdomain reachable, first-run setup flow works, lifecycle).

## Validation
- Catalog UI shows PocketID; pod `running`; subdomain serves; setup flow reachable; lifecycle works.

## References
- Selection `0t1.1`; downstream SSO feature `fluxvale-y37`.

## Completion
- [ ] _to be filled on completion_
