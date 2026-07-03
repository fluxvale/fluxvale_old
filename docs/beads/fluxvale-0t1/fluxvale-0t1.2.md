# fluxvale-0t1.2 — Deployer enabler: per-app mount-path + command/args override

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1` · **Depends on:** `fluxvale-0t1.1`

## Goal
Add a deployer capability so an AppVersion can specify a custom data **mount path** and optional **command/args override**, instead of the hardcoded `/data` PVC + image default command.

## Context
The deployer (`pod.ex` + `clients/k8s/resources/{persistent_volume_claim,deployment}.ex`) hardcodes the PVC at `/data` and uses the image's default command. SilverBullet (`0t1.3`) writes to `/space`, so it needs either a `/space` mount or a `silverbullet /data` command override. This enabler unblocks SilverBullet and makes every future non-`/data` app trivial.

## Scope
- AppVersion fields: e.g. `data_mount_path` (default `/data`) and optional `command`/`args`.
- Deployer reads them when building the PVC mount + container spec.
- Backward compatible: absent → current `/data` + default command behavior.

## Validation
- An app declaring `data_mount_path: /space` (or a command override) deploys with data persisted at the right path.
- Existing Kavita behavior unchanged.

## References
- Selection `fluxvale-0t1.1`; unblocks `fluxvale-0t1.3` (SilverBullet).

## Completion
- [ ] _to be filled on completion_
