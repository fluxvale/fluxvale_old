# fluxvale-vfz.2 — Per-pod SFTPGo sidecar deployment + PVC wiring (sftp_enabled)

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.1`

## Goal
Add the `sftp_enabled` flag to the Pod resource and extend the deployer to inject an SFTPGo sidecar container into each app pod's Deployment when enabled. The sidecar mounts the `storage` volume (`app-data` PVC → `/data`) and runs SFTPGo on an internal port — **not externally exposed** (the shared gateway in `.7` proxies to it).

## Context
Second sub-task of the file-access epic. The sidecar is the PVC-mounted SFTP endpoint that the shared gateway (`.7`) connects to via SFTPGo's SFTP-backend feature. This task only deploys the sidecar and wires the volume — external exposure and credential management are `.7`/`.3`/`.4`.

**Architecture refinement (2026-07-09):** The original `vfz.1` spike chose "per-pod SFTPGo sidecar only" with NodePort exposure. During `.2` planning, a sub-spike found that Traefik HostSNI cannot multiplex SSH on a shared port (SSH has no SNI field), and NodePort gives a non-standard port that's hard to migrate post-launch. The architecture was refined to **gateway + sidecar**: a shared SFTPGo gateway (`.7`) routes by username on port 22, proxying to each pod's sidecar via SFTP backend. The sidecar (this task) is unchanged in its core responsibility — mount the PVC, run SFTPGo internally — but is no longer directly exposed.

## Decisions

### sftp_enabled — per-pod user toggle, default off (billing-justified)
- **`sftp_enabled` boolean attribute on the Pod resource**, default `false`. User toggles in Pod Settings (`.5`).
- **Billing rationale:** the SFTPGo sidecar adds ~50–100 MB RAM idle. Since FluxVale charges users for pod resources, the user must explicitly opt into the sidecar's cost.
- **Toggling on/off triggers a pod redeploy** (adding/removing a container requires recreating the pod).
- **Create-only for now:** `sftp_enabled` is accepted in the `:create` action but not `:update`. Post-create toggling (enable/disable on a running pod) requires a redeploy path that doesn't exist yet — the `:deploy` action only runs from `:pending`/`:error`. Pod Settings UI (`.5`) will handle the toggle UX; the redeploy mechanism is deferred to `.5` or a follow-up.
- **Catalog-driven default (future):** a `sftp_supported` capability flag on the catalog app definition will control whether SFTP is offered for a given app (Kavita: `true`, ActualBudget: `false`) and drive the default value when creating a pod. The SFTPGo image/version stays as platform-level config (`compile_env`), NOT per-app catalog data — it's uniform infra, not an app-specific concern. This catalog integration is scope for the catalog epic (`fluxvale-0t1`) or `.5`, not `.2`.

### SFTPGo sidecar configuration
- **Image:** `sftpgo/sftpgo` (pin a specific version tag — TBD during implementation; latest stable is v2.7.x).
- **Ports:** SFTP on 2022, HTTP (REST admin API) on 8080 — both internal (ClusterIP only).
- **Volume:** mounts the same `storage` volume (`app-data` PVC → `/data`) as the app container — RWO-safe co-location.
- **Data provider:** SQLite, in-container, ephemeral. The sidecar has a single service-account user (for the gateway to connect as). Re-provisioned at pod start. No persistence needed — the gateway manages user lifecycle.
- **Resource limits:** `requests: { cpu: 50m, memory: 64Mi }, limits: { cpu: 200m, memory: 256Mi }`. Tune after PoC.

### Deployer changes
- **`pod.ex`:** add `sftp_enabled` boolean attribute (public, writable by pod owner).
- **`deployment.ex`:** extend to support multi-container Deployments. Conditionally inject the SFTPGo sidecar when `sftp_enabled` is true. The sidecar shares the existing `storage` volume mount.
- **New ClusterIP Service** for the sidecar's SFTP port (so the gateway can reach it via `sftpgo-sidecar.app-<id8>.svc.cluster.local:2022`).

### Implementation sequencing
1. Pod resource: `sftp_enabled` attribute + migration.
2. Deployer: multi-container Deployment + sidecar injection logic.
3. ClusterIP Service for sidecar.
4. Local kind PoC: deploy a test pod with `sftp_enabled: true`, verify sidecar starts, SFTPGo REST API responds, SFTP login within the cluster writes to `/data`.

## Scope
- Add `sftp_enabled` attribute to Pod resource (Ash resource + migration)
- Extend `deployment.ex` to inject SFTPGo sidecar when enabled
- Create per-pod ClusterIP Service for the sidecar's SFTP port
- Local kind PoC: sidecar starts, internal SFTP login writes to `/data`

## Out of scope (deferred)
- Shared gateway deployment + port 22 exposure → `.7`
- WebClient IngressRoute → `.7`
- Automated user provisioning via REST API → `.3`/`.4`
- Credential lifecycle (generate/rotate/revoke) → `.4`
- Pod Settings UI toggle → `.5`
- OIDC SSO wiring → `.3`
- Billing metering → `fluxvale-bzf`

## Validation
- `sftp_enabled: true` pod deploys with two containers (app + sftpgo sidecar)
- SFTPGo sidecar starts and its REST admin API responds on port 8080 (within the cluster)
- SFTP login (with a manually-created test user for the PoC) succeeds via the ClusterIP Service
- File written via SFTP appears at `/data` inside the app container
- `sftp_enabled: false` pod deploys with only the app container (no sidecar)

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.1` (spike decision)
- Blocks: `fluxvale-vfz.7` (gateway proxies to this sidecar), `fluxvale-vfz.6` (closeout)
- Deployer: `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (needs multi-container support)
- Pod resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- SFTPGo docs: https://docs.sftpgo.com/
- SFTPGo SFTP backend (how `.7`'s gateway connects to this sidecar): https://docs.sftpgo.com/enterprise/sftpfs/

## Completion
- **Status:** In Progress
- **Claimed at:** 2026-07-09
- **Closed at:** —
- **Merged via:** PR #271 — CI pending, awaiting review
