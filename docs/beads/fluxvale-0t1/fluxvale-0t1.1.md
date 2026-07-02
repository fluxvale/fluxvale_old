# fluxvale-0t1.1 — App selection + deployer-compatibility criteria

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-0t1`

## Goal
Decide the 4-5 dogfood apps and document why each is compatible with the current deployer. This is the **enabler/gate** for the per-app seed tickets (`0t1.2`–`0t1.5`).

## Context
Catalog plumbing is built; only Kavita is seeded. The deployer has hard constraints (single HTTP port, `/data`-only PVC mount, single Deployment). App choice must respect these or flag a minimal code change.

## Decisions / Scope
- Evaluate candidates against the constraints; prefer **zero-config** apps (avoids the `1pc.3` env-form dependency).
- Produce a selection doc (here, under `docs/beads/fluxvale-0t1/`) listing each chosen app: image, port, resource defaults, mount-path needs, required env config (if any).
- Ensure lineup diversity (first four = media; #5 = non-media).

## Validation
- Selection doc committed; each chosen app verified single-port + `/data`-compatible.

## References
- `pod.ex`, `clients/k8s/resources/*`; seed pipeline `priv/repo/seeds/`; env-form epic `fluxvale-1pc.3`.

## Completion
- [ ] _to be filled on completion_
