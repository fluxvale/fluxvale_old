# fluxvale-vfz.7 — Shared SFTPGo gateway (port 22, SFTP-backend routing) + WebClient exposure

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.2`

## Goal
Deploy a shared SFTPGo gateway in the platform namespace that fronts all SFTP-enabled pods on port 22, routing by username to each pod's sidecar (`.2`) via SFTPGo's native SFTP-backend feature. Also expose the WebClient via an HTTP IngressRoute on the gateway.

## Context
Third-layer task of the file-access epic. The per-pod sidecar (`.2`) mounts the PVC and runs SFTPGo internally, but isn't externally exposed. This task deploys the **shared gateway** that gives users a single, stable SFTP endpoint (`sftp.fluxvale.app:22`) with per-pod username routing — PikaPods-parity UX.

**Why a gateway instead of per-pod NodePort:** The `.2` planning sub-spike (2026-07-09) found that Traefik HostSNI cannot multiplex SSH on a shared port (SSH has no TLS SNI field). NodePort gives a non-standard port (`:31234`) that's hard to migrate post-launch (users save configs). A shared gateway using SFTPGo's SFTP-backend feature solves both: standard port 22, single hostname, username-based routing — and the gateway never touches a PVC (sidestepping the RWO problem that killed Candidate B in the spike).

### Architecture
```
User (rclone/FileZilla)
  → sftp.fluxvale.app:22
    → Shared SFTPGo Gateway (platform namespace)
      → authenticates user p<id8>
      → SFTP backend → sidecar.app-<id8>.svc.cluster.local:2022
        → /data (PVC, RWO-safe — sidecar co-located on same node)
```

The WebClient also runs on the gateway (single HTTP port), exposed via a Traefik HTTP IngressRoute at `files.fluxvale.app`. Auth is OIDC SSO via Authentik (wired in `.3`); this task only creates the IngressRoute.

### How this relates to the vfz.1 spike
The spike chose Candidate A (per-pod sidecar) and rejected Candidate B (shared gateway) because "a shared gateway would need to mount every user PVC." This gateway does NOT mount PVCs — it proxies via SFTP to the sidecars. The rejection reason doesn't apply. The architecture is a refinement: **Candidate A sidecar (for RWO-safe PVC access) + a non-mounting gateway on top (for port-22 routing).** Both use SFTPGo Community (AGPLv3).

## Decisions

### Port 22 exposure
- **Single NodePort** mapping to host port 22 (e.g., K8s NodePort 30022 → socat/iptables forward to host `:22`). This follows the existing FluxVale pattern (`infra/ansible/roles/traefik_routing` uses socat for host→NodePort forwarding).
- **Future hardening (deferred):** MetalLB for a dedicated LoadBalancer IP, removing the NodePort/socat layer.

### SFTP-backend user config
- Each gateway user has `fsconfig.sftpfs` pointing to the pod's sidecar:
  - **Endpoint:** `sftpgo-sidecar.app-<id8>.svc.cluster.local:2022`
  - **Username/password:** the sidecar's internal service-account creds
  - **SFTP root directory:** `/data`
  - **Buffering:** 8 MB (overlaps round-trips for cluster-internal SFTP proxy performance)
- SFTPGo maintains a **pool of cached SFTP connections** to sidecars (30s idle cleanup) — no per-request connection overhead.

### Gateway data provider
- **PostgreSQL** (shared with the platform DB) — gateway users must persist across restarts (unlike sidecar users which are ephemeral/re-provisioned). SFTPGo supports PostgreSQL as a data provider.
- Gateway admin creds stored as a K8s Secret in the platform namespace.

### WebClient on the gateway
- **Single URL:** `files.fluxvale.app` → gateway HTTP port → WebClient.
- OIDC SSO (`.3`) routes the authenticated user to the right SFTP-backend user/pod.
- No per-pod WebClient URLs needed — the gateway is the single WebClient entry point for all pods.

### Resource limits
- The gateway handles all SFTP users, so it needs more headroom than a sidecar:
  - `requests: { cpu: 100m, memory: 128Mi }, limits: { cpu: 500m, memory: 512Mi }`

### AGPLv3 licensing
- SFTPGo Community is AGPLv3. FluxVale deploys it unmodified as a Docker container (no source modifications), so copyleft obligations don't trigger. The SFTP backend and WebClient are both Community-edition features (confirmed via the GitHub README feature table).

## Scope
- Deploy shared SFTPGo gateway (Deployment + Service in platform namespace)
- Configure data provider (PostgreSQL) + admin creds (K8s Secret)
- Expose SFTP on port 22 (NodePort → host port forward)
- Configure SFTP-backend users via REST API (PoC: manually create one test user pointing to a test pod's sidecar from `.2`)
- Expose WebClient via Traefik HTTP IngressRoute (`files.fluxvale.app`)
- End-to-end PoC: SFTP login via gateway → proxied to sidecar → write file → verify at `/data`

## Out of scope (deferred to .3/.4/.5)
- Automated user provisioning (pod enable/disable → gateway user create/delete) — `.3`/`.4`
- OIDC SSO wiring — `.3`
- Credential lifecycle (generate/rotate/revoke) — `.4`
- Pod Settings UI — `.5`

## Validation
- Gateway SFTPGo running in platform namespace, REST admin API responds
- SFTP login via `sftp.fluxvale.app:<port>` with a test user succeeds
- File written via gateway SFTP appears at `/data` inside the app container (proxied through sidecar)
- WebClient URL (`files.fluxvale.app`) returns the SFTPGo WebClient page
- Connection pooling works (second SFTP login reuses cached connection to sidecar)

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.2` (sidecar must exist for gateway to proxy to)
- Blocks: `fluxvale-vfz.3` (auth wires against gateway user DB), `fluxvale-vfz.6` (closeout)
- SFTPGo SFTP backend docs: https://docs.sftpgo.com/enterprise/sftpfs/
- SFTPGo Community edition (AGPLv3, includes SFTP backend + WebClient): https://github.com/drakkan/sftpgo
- Traefik TCP + SSH (HostSNI infeasible — why we need the gateway): https://community.traefik.io/t/use-sslh-behind-traefik/6309
- PikaPods SFTP model (port 22, per-pod username reference): https://docs.pikapods.com/manage/files
- Existing host→NodePort forwarding pattern: `infra/ansible/roles/traefik_routing/`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
