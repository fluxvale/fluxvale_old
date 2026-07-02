# fluxvale-0t1.2 — Seed + verify: Audiobookshelf

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`

## Goal
Add Audiobookshelf to the catalog and verify it deploys + runs on staging with a reachable subdomain.

## Context
After selection (`0t1.1`). Additive idempotent seed modeled on the Kavita entry. Audiobookshelf is a single-HTTP-port media server; verify its config/data mount against the deployer's hardcoded `/data` mount.

## Scope
- Add entry to `priv/repo/seeds/catalog_data.yaml`: name/slug/tagline/description/icon/source/docs URLs + AppVersion (image/port/default cpu/memory/storage).
- `configurable_env_vars` schema only if the app requires user config.
- Deploy on staging: create pod → confirm `running` → subdomain serves app → lifecycle (stop/start/destroy) works.

## Validation
- Catalog UI shows Audiobookshelf; pod `running`; subdomain serves over HTTPS; lifecycle actions succeed.

## References
- Template: Kavita entry in `catalog_data.yaml`; `catalog_data.ex` loader.

## Completion
- [ ] _to be filled on completion_
