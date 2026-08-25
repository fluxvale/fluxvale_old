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
- **SFTP on host port 22 (PikaPods-parity).** PikaPods uses port 22 exclusively ("Port: This is always 22" — docs.pikapods.com/manage/files), with username `p<id8>`. We match this so customers never configure a non-standard port (which is hard to migrate post-launch — the gateway's whole reason for existing).
- **Prerequisite: relocate the server's own SSH off port 22.** The Netcup box currently runs SSH on `:22` (`infra/ansible/roles/ssh/defaults/main.yml: ssh_port: 22`; UFW whitelists 22). To free host `:22` for SFTP, the server SSH moves to a non-standard port (e.g. `22222`). This is an **Ansible change against the live Netcup server** = live-server-execution, requiring explicit permission + the `live-server-testing` skill before apply. On local kind there is no SSH-on-22 conflict (no host SSH), so PoC work is unaffected.
- **Gateway exposure mechanism:** single NodePort (e.g. 30022) → socat/iptables forward to host `:22`, reusing the existing FluxVale pattern (`infra/ansible/roles/traefik_routing` uses socat for host→NodePort forwarding).
- **Future hardening (deferred):** MetalLB for a dedicated LoadBalancer IP, removing the NodePort/socat layer.

### SFTP-backend user config
- Each gateway user has `fsconfig.sftpfs` pointing to the pod's sidecar:
  - **Endpoint:** `sftpgo.app-<id8>.svc.cluster.local:2022` (Service is named `sftpgo`, not `sftpgo-sidecar` — confirmed in `pod.ex:623`; the `.2` doc's `sftpgo-sidecar` name was aspirational, the shipped code creates `sftpgo`)
  - **Username/password:** the sidecar's internal service-account creds
  - **SFTP root directory:** `/data`
  - **Buffering:** 8 MB (overlaps round-trips for cluster-internal SFTP proxy performance)
- SFTPGo maintains a **pool of cached SFTP connections** to sidecars (30s idle cleanup) — no per-request connection overhead.

### Gateway data provider
- **SQLite on a PVC** (deviation from the original PostgreSQL plan — recorded 2026-07-13). Rationale: the gateway user table is tiny (one row per SFTP-enabled pod), the gateway is a single replica (`strategy: Recreate`), and SQLite+PVC already satisfies the real requirement ("users persist across restarts"). It also runs on local kind (no PG there) for the PoC. PostgreSQL remains the upgrade path if the gateway ever needs HA / multi-replica — set `SFTPGO_DATA_PROVIDER__DRIVER` + host/db/creds pointing at the CloudNativePG cluster (`fluxvale-staging-db-rw.fluxvale-staging.svc:5432`) and drop the PVC.
- Gateway admin provisioning is a documented post-deploy step (see PoC README); prod should wire it through a Secret via `infra/ansible/roles/fnox/defaults/main.yml` (`fnox_platform_secrets`). No password is committed to the manifest.

### WebClient on the gateway
- **Single URL:** `files.fluxvale.app` → gateway HTTP port → WebClient.
- OIDC SSO (`.3`) routes the authenticated user to the right SFTP-backend user/pod.
- No per-pod WebClient URLs needed — the gateway is the single WebClient entry point for all pods.

### Resource limits
- The gateway handles all SFTP users, so it needs more headroom than a sidecar:
  - `requests: { cpu: 100m, memory: 128Mi }, limits: { cpu: 500m, memory: 512Mi }`

### AGPLv3 licensing
- SFTPGo Community is AGPLv3. FluxVale deploys it unmodified as a Docker container (no source modifications), so copyleft obligations don't trigger. The SFTP backend and WebClient are both Community-edition features.
- **sftpfs license verified (2026-07-13):** `internal/vfs/sftpfs.go` in `drakkan/sftpgo` is AGPLv3-licensed with no enterprise build-tag (unlike `s3fs`/`gcsfs`/`azblobfs` which ship `_disabled.go` pairs). It compiles into the default Community image `ghcr.io/drakkan/sftpgo`. The `docs.sftpgo.com/enterprise/sftpfs/` URL is a docs-site restructure, not a license gate. The PoC will empirically confirm the Community image accepts an sftpfs-backed user.

## Scope
**This PR: manifests + local kind PoC** (no live-server execution; local kind has no host SSH-on-22 conflict, so SFTP can bind `:22` directly).
- Deploy shared SFTPGo gateway (Deployment + Service in `platform` namespace)
- Configure data provider (PostgreSQL) + admin creds (K8s Secret)
- Expose SFTP (NodePort → host port; `:22` on local kind)
- Configure SFTP-backend users via REST API (PoC: manually create one test user pointing to a test pod's sidecar from `.2`)
- Expose WebClient via Traefik HTTP IngressRoute (`files.fluxvale.app`)
- End-to-end PoC on local kind: SFTP login via gateway → proxied to sidecar → write file → verify at `/data`

## Out of scope
### Deferred to staging follow-up (tracked separately — file a beads issue)
- **Staging apply** of the gateway (SSH into Netcup → kubectl/Flux; live-server-execution)
- **Server SSH-port relocation** (`infra/ansible/roles/ssh`: `ssh_port: 22 → 22222`) to free host `:22` for SFTP on the Netcup box — live Ansible change against production server, needs `live-server-testing` + explicit permission

### Deferred to .3/.4/.5
- Automated user provisioning (pod enable/disable → gateway user create/delete) — `.3`/`.4`
- OIDC SSO wiring — `.3`
- Credential lifecycle (generate/rotate/revoke) — `.4`
- Pod Settings UI — `.5`

## Validation

**This PR: local kind PoC — PASSED (2026-07-13).** Full procedure in
`infra/kubernetes/sftpgo-gateway-poc/README.md`. Results:

- ✅ Gateway SFTPGo running in `platform` ns; REST admin API responds (JWT issued).
- ✅ **sftpfs accepted by the Community image** — gateway user `puser` created with `filesystem.provider: 5` → `sftpgo.app-poctest.svc:2022`. (Confirms the core license/edition assumption.)
- ✅ SFTP login at the gateway as `puser` succeeds (password auth, SSH negotiated).
- ✅ File written via gateway SFTP → **landed at `/data/poc-test.txt` in the sidecar pod** (proxied through sftpfs); contents match byte-for-byte.
- ✅ Read-back (download via gateway) matches the original.
- ✅ WebClient/WebAdmin HTTP surface responds (`/web/admin/login` 200, `/web/client` 302→login).
- ✅ Connection pooling active — gateway log shows `sftpCache: adding new connection ... active connections: 1` and `sftpfs "sideuser@sftpgo.app-poctest.svc:2022": try to open a new connection`.

**Follow-up: staging apply** (the `fluxvale-staging` / `platform` namespaces on the Netcup k3s cluster).

⚠️ **Live-server-execution required for the staging apply.** It is a state change on the real Netcup server. Per the AGENTS.md Live Server Execution Rule: load `live-server-testing`, present the change summary, and get explicit permission before any apply. Tracked in the staging-follow-up beads issue (staging apply + server SSH-port relocation).

- Gateway reachable at `sftp.fluxvale.app:22` (host `:22` freed by relocating server SSH) and `files.fluxvale.app` (WebClient), once the gateway is wired into `infra/flux/kustomization.yaml` and applied.

### Hardening surfaced by the PoC (for `.3`/`.4`/staging)
- Gateway logs `login without host key validation` for each sidecar connection. Prod user provisioning should set `filesystem.sftpconfig.fingerprints` to the sidecar host key (MITM prevention).
- **SFTPGo regenerates SSH host keys on every restart** (default `sftpd.host_keys: []`). Prod should persist host keys via SFTPGo's native `checkHostKeyAutoGeneration` — set `SFTPGO_SFTPD__HOST_KEYS__0/1/2` to paths with `id_*` basenames on a PVC so (a) client `known_hosts` stays stable across restarts and (b) the sidecar `fingerprints` hardening above stays valid. **Correction (2026-07-20):** this doc originally suggested `sftpgo gen host_keys` — that command does NOT exist (`internal/cmd/gen.go` registers no subcommands). The native auto-generation approach is what vfz.8 actually shipped (PR #304, validated on staging). See `docs/infra/sftpgo-operator.md` §4. Tracked → shipped in fluxvale-vfz.8.
- Default-admin bootstrap env vars are PoC-only; prod provisions the admin via a Secret (extend `infra/ansible/roles/fnox/defaults/main.yml` `fnox_platform_secrets`) — never commit a password.
- The `Certificate` was dropped in favor of the existing wildcard `*.fluxvale.app` cert (`wildcard-fluxvale-app-tls`, Reflector-replicated).

### Resolved questions
1. **Staging access method — RESOLVED (2026-07-13).** Staging K8s is reached by **SSH-ing into the Netcup server** (no staging kubeconfig is carried locally). Applies only to the staging-apply follow-up.
2. **Sequencing — RESOLVED (2026-07-13).** This PR = manifests + local kind PoC. Staging apply is a tracked follow-up (see staging-follow-up beads issue).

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
- **Status:** Closed — manifests + local kind PoC delivered; staging apply split to fluxvale-vfz.8
- **Claimed at:** 2026-07-13
- **Closed at:** 2026-07-13
- **Merged via:** PR #282
- **Outcome:** Shared SFTPGo gateway manifests (Deployment, Services, IngressRoute) + local kind PoC proving the Community sftpfs proxy chain end-to-end (sftp → gateway → sidecar → /data). Staging apply + SSH-port relocation tracked in fluxvale-vfz.8.
