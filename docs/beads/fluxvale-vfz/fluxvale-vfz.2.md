# fluxvale-vfz.2 — Gateway deployment + PVC wiring (per spike outcome)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.1`

## Goal
Deploy the SFTP gateway architecture selected in the spike (`.1`) and wire it to app pod PVCs so SFTP users land in the pod's `/data` directory.

## Context
Second sub-task of the SFTP Gateway epic. Implementation is fully gated on the spike's decision — the work shape differs significantly between Candidates A (sidecar), B (shared gateway), and C (exec-backed). This task takes the spike's recommendation and builds it.

## Decisions
- **Architecture: per-pod SFTPGo sidecar (Candidate A).** Per the `vfz.1` spike (closed 2026-07-08), the gateway is a second container in each app pod's Deployment, sharing the `storage` volume (`app-data` PVC → `/data`). This is the only storage-compatible option on RWO `local-path`.
- **Deployer change required:** extend `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` to support multi-container Deployments (it currently builds a single `app` container). Inject the SFTPGo sidecar only when SFTP is enabled for the pod.
- **Per-pod enable flag:** add an attribute on the Pod resource (e.g. `sftp_enabled`) to gate sidecar injection — default off (opt-in per Pod Settings).
- **SFTPGo user provisioning:** via SFTPGo's REST admin API at pod start; per-pod credentials stored as a K8s Secret, owner-derived (feeds `.3`/`.4`).
- **TCP exposure (to verify first):** preferred = Traefik TCP `entryPoint` + HostSNI routing on a shared port (e.g. 2222). **First sub-step of this task is a sub-spike** confirming Traefik can SNI-route SSH on a shared port. Fallback if infeasible: per-pod NodePort, or SFTPGo's built-in HTTPS/WebDAV-on-subdomain.
- **No FluxCD platform-service manifests needed** — unlike Candidates B/C, the gateway is not a platform-level service; it lives inside each app pod's Deployment.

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
- Deployer: `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (needs multi-container support)
- **No dependency on `fluxvale-fhb`** — Candidate C (exec-backed) was rejected; the sidecar shares the volume directly, not via `pods/exec`.

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
