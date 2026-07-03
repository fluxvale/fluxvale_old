# fluxvale-0t1.3 — Seed + verify: SilverBullet

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`, `fluxvale-0t1.2`

## Goal
Add SilverBullet (note-taking PKM) to the catalog and verify it deploys + runs on staging.

## Context
After selection (`0t1.1`) and the mount-path enabler (`0t1.2`). Single container, port 3000, space at `/space` — **requires `0t1.2`** to persist data (mount at `/space` or override command to `silverbullet /data`).

Note: SilverBullet's auth is a single env var `SB_USER=user:password` — it is the ideal showcase for the credential-bootstrapping feature (`fluxvale-q1b`, now launch-scoped).

## Scope
- Add App + AppVersion to `catalog_data.yaml` (image/port/resource defaults); `configurable_env_vars` for `SB_USER` (secret).
- Deploy + verify on staging (running, subdomain reachable, data persists across restart, lifecycle).

## Validation
- Catalog UI shows SilverBullet; pod `running`; subdomain serves; data persists; lifecycle works.

## References
- Selection `0t1.1`; enabler `0t1.2`; credential feature `fluxvale-q1b`.

## Completion
- [ ] _to be filled on completion_
