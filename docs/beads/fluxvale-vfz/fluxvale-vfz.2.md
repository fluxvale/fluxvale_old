# fluxvale-vfz.2 — Gateway deployment + PVC wiring (per spike outcome)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.1`

## Goal
Deploy the SFTP gateway architecture selected in the spike (`.1`) and wire it to app pod PVCs so SFTP users land in the pod's `/data` directory.

## Context
Second sub-task of the SFTP Gateway epic. Implementation is fully gated on the spike's decision — the work shape differs significantly between Candidates A (sidecar), B (shared gateway), and C (exec-backed). This task takes the spike's recommendation and builds it.

## Decisions
- **Defer all implementation decisions to the spike outcome.** This task's plan should be re-written after `.1` closes, with concrete steps for the chosen architecture.
- **Update the deployer** (`apps/platform/lib/flux_vale/clients/k8s/resources/`) if Candidate A (sidecar) is chosen — the deployer currently builds single-container Deployments.
- **Update FluxCD manifests** if the gateway is a platform-level service (Candidates B/C).

## Scope
- Deploy the chosen gateway in the cluster
- Wire it to app pod PVCs (mount path, permissions)
- Verify SFTP reachability from outside the cluster (subdomain/port)

## Validation
- SFTP gateway running in-cluster
- Can SFTP to a test pod's PVC and write a file
- File appears at `/data` inside the app container

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.1` (spike decision)
- Blocks: `fluxvale-vfz.3` (auth), `fluxvale-vfz.6` (closeout)
- Deployer: `apps/platform/lib/flux_vale/clients/k8s/resources/`
- May depend on `fluxvale-fhb.1` (RBAC) if Candidate C (exec-backed)

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
