# fluxvale-0t1.1 — App selection + deployer-compatibility criteria

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1`

## Goal
Finalize and document the launch catalog lineup and each app's deployer compatibility.

## Decision (lineup confirmed)
Launch catalog = **Kavita** (already seeded) + **SilverBullet** + **PocketID** (3 apps — meets the "3-5" minimum). Media apps (Jellyfin/Komga/Audiobookshelf) dropped — no video-hosting interest / redundant with Kavita.

## Scope
- Document each app's deployer fit against the constraints (single HTTP port, `/data` PVC mount, single Deployment):
  - **Kavita**: ✅ uses `/data`.
  - **PocketID**: ✅ port 1411, data in `/data` — perfect fit.
  - **SilverBullet**: ⚠️ port 3000 but writes to `/space` — needs the per-app mount-path/command override (spun out as `fluxvale-0t1.2`).
- Record resource defaults, mount-path needs, and any required env config per app.

## Validation
Selection doc committed under `docs/beads/fluxvale-0t1/`; each app's compatibility + the SilverBullet enabler requirement recorded.

## References
- `pod.ex`, `clients/k8s/resources/*`; seed pipeline `priv/repo/seeds/`; env-form epic `fluxvale-1pc.3`.

## Completion
- [ ] _to be filled on completion_
