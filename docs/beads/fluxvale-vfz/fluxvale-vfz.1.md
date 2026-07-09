# fluxvale-vfz.1 — Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** —

## Goal
Produce a decision doc evaluating three SFTP-gateway architectures and selecting one for implementation in `.2`.

## Context
First sub-task of the SFTP Gateway epic (`fluxvale-vfz`). The architecture choice gates all subsequent work — deployment shape, auth model, and credential provisioning all depend on it. This is a research/design task, not implementation.

## Decisions
**DECIDED: Candidate A — per-pod SFTPGo sidecar.** The three candidates were evaluated against: multi-tenancy isolation, storage-access compatibility (RWO `local-path` PVCs), auth-integration effort, per-pod resource overhead, and operational complexity. Verdict + rationale in the [Spike Decision (Outcome)](#spike-decision-outcome) section below; the candidate descriptions are retained for reference.

### Candidate A — per-pod SFTPGo sidecar
A second container in each app pod's Deployment, sharing the `data` volume mount, running [SFTPGo](https://github.com/sftpgo/sftpgo) (mature, Go, supports SFTP/FTP/WebDAV, has its own auth). Exposed via a second IngressRoute on port 22 (or a separate subdomain).
- **Pro:** Clean isolation (one SFTP instance per pod); standard K8s pattern; SFTPGo is battle-tested.
- **Con:** Resource overhead per pod; SFTPGo has its own user system (needs syncing with FluxVale identity); requires deployer changes for multi-container pods; SFTP on port 22 needs a dedicated IP or non-standard port per pod.

### Candidate B — shared SFTP gateway service
One SFTPGo (or similar) instance in the platform namespace, fronting all app PVCs. Requires either RWX storage (FluxVale uses RWO local-path) or a volume-attach/detach mechanism.
- **Pro:** Single service to operate; no per-pod overhead.
- **Con:** **Likely incompatible with current storage** (RWO local-path can't be mounted RWX across nodes); cross-namespace volume mounting is complex; single point of failure.

### Candidate C — exec-backed SFTP
An SFTP server that proxies to `kubectl exec` against the app pod (no real SFTP daemon in the pod). Implementable as a custom service or via a tool like [ssh-vault](https://github.com/ssh-vault/ssh-vault)-style shims.
- **Pro:** No changes to app pods; reuses the `pods/exec` RBAC from `fluxvale-fhb.1`; storage stays where it is.
- **Con:** Custom build (no off-the-shelf solution); exec overhead per operation; hardest to make robust.

## Spike Decision (Outcome)

**Chosen: Candidate A — per-pod SFTPGo sidecar container**, added to each app pod's Deployment as a second container sharing the `storage` volume (`app-data` PVC → `/data`).

### Facts gathered (decisive constraints)

1. **Storage is RWO `local-path`, node-pinned.** PVCs are created with `accessModes: [ReadWriteOnce]` (`apps/platform/lib/flux_vale/clients/k8s/resources/persistent_volume_claim.ex:33`) and the cluster uses the k3s `local-path` provisioner (`infra/ansible/roles/postgresql_clusters/templates/cluster.yaml.j2:21`). An RWO PVC can be mounted by at most one node at a time.
2. **Pod deploy model is per-pod single-container.** Each user pod → its own namespace `app-<id8>` with a single-container Deployment `app`; the PVC `app-data` is mounted as volume `storage` at `/data` when `storage_gb > 0` (`pod.ex:593-601,700-701`; `deployment.ex:353-371`). A sidecar sharing that same volume is a standard, low-risk extension.
3. **No `pods/exec` and no exec client exist.** The platform ClusterRole (`infra/flux/rbac/platform-cluster-role.yaml`) grants no `pods/exec`, and a codebase grep finds no SPDY/WebSocket/exec client. `kubectl exec` is tunneled over SPDY/WebSocket, which `Kubereq` does not provide. Building any exec capability is greenfield work (this is exactly what `fluxvale-fhb.1`/`.2` build).
4. **HTTP IngressRoutes can't carry SFTP.** Traefik is configured for HTTP(S) IngressRoutes. SFTP is raw TCP/SSH and needs a TCP entrypoint (Traefik TCP entryPoint + HostSNI, a NodePort, or a LoadBalancer), not an HTTP route.

### Verdict + rationale

Candidate A wins because it is the **only option compatible with the existing storage** and a **native protocol fit**:

- **Storage-compat (decisive).** A sidecar runs in the same pod as the app container, so the RWO PVC is mounted on the same node — guaranteed co-location. This sidesteps the single biggest architectural risk entirely.
- **Native SFTP fit.** SFTP is a long-lived, multiplexed SSH subchannel protocol. SFTPGo runs a real, battle-tested SFTP daemon — the protocol is its first-class concern. (See why this disqualifies C below.)
- **Maturity + provisioning.** SFTPGo (Go, actively maintained) exposes a REST admin API for user/virtual-folder creation, so `.3`/`.4` can provision per-pod users derived from FluxVale identity and store generated credentials as K8s Secrets — no per-pod daemon config sync needed.
- **Clean multi-tenancy.** One SFTPGo instance per pod → blast radius is a single pod; a compromised SFTP login cannot reach another tenant's files.

### Rejected alternatives (why)

- **Candidate B (shared gateway) — REJECTED on storage.** A single platform-level SFTPGo pod would need to mount every user PVC. RWO `local-path` is node-pinned, so a PVC on node N cannot be RWX-mounted by a gateway on node M. Making B work requires migrating to RWX storage (NFS / Longhorn / CephFS) — a major, out-of-scope infrastructure change with its own reliability/cost tradeoffs. Cross-namespace volume mounting is also operationally fragile.
- **Candidate C (exec-backed SFTP) — REJECTED on protocol mismatch.** Proxying a continuous, multiplexed SSH protocol onto `kubectl exec` (a request/response, SPDY-tunneled, one-shot-command mechanism) is a fundamental semantic mismatch. There is no off-the-shelf implementation; building a robust SFTP-subsystem-over-exec proxy is a large, novel undertaking. Note: exec-backing **does** remain the right choice for `fluxvale-fhb` (discrete file operations: `ls`, `tar` stream upload/download, `mkdir`) — but it is wrong for SFTP's continuous streaming model. C was also the *only* option that would have coupled `vfz` to `fhb`'s `pods/exec` work; rejecting it fully decouples the two epics.

### Cross-epic dependency finding (answers the parallel-execution question)

**`vfz` (SFTP) and `fhb` (Web File Manager) are now fully decoupled and can proceed in true parallel**, because:
- Candidate C (exec-backed SFTP) was the sole option that would have shared `fhb.1`'s `pods/exec` RBAC and `fhb.2`'s exec client. Choosing A (sidecar) removes that coupling entirely.
- The two paths now have **completely independent architectures**: `fhb` = exec-backed web ops against the app container; `vfz` = SFTPGo sidecar daemon. They share neither RBAC, nor client code, nor deployer changes beyond each owning its own.

Recommended sequencing (informs epic docs):
1. Run **`fhb` (P1) as the lead** — it's the primary path, higher priority, and unblocks the launch catalog (Kavita/Komga/Audiobookshelf).
2. Run **`vfz` (P2) fully in parallel** — no need to wait on `fhb.1`/`.2`. The old "kick off `vfz.1` early to de-risk exec coupling" concern is now moot.

### Architecture refinement (2026-07-09, during `.2` planning)

> **Update:** The architecture was refined during `.2` planning. The TCP exposure sub-spike (the first item below) found that **Traefik HostSNI cannot multiplex SSH on a shared port** — SSH has no TLS SNI field. Per-pod NodePort was the fallback, but it gives a non-standard port (`:31234`) that's hard to migrate post-launch.
>
> **Resolution:** A **shared SFTPGo gateway** (new task `.7`) was added on top of the sidecar. The gateway routes by username on port 22 (PikaPods-parity UX), proxying to each pod's sidecar via SFTPGo's native SFTP-backend feature. The gateway does NOT mount PVCs — it proxies via SFTP, so Candidate B's rejection reason (RWO node-pinning) doesn't apply. This is a refinement of Candidate A (sidecar), not a reversal. See `docs/beads/fluxvale-vfz/fluxvale-vfz.7.md` for the gateway task.

### Impact on `.2` (sidecar deployment + PVC wiring)

The deployment task can now be planned concretely:
- **Extend the deployer** (`deployment.ex`) to support multi-container Deployments — inject an SFTPGo sidecar container that mounts the existing `storage` volume (`app-data` → `/data`).
- **Per-pod SFTP enable flag** on the Pod resource (e.g. `sftp_enabled`) gating sidecar injection.
- **SFTPGo user provisioning** via its REST admin API at pod start; per-pod credentials stored as a K8s Secret, owner-derived (feeds `.3`/`.4`).
- **TCP exposure**: Traefik TCP `entryPoint` + HostSNI routing on a shared port (e.g. 2222) is the preferred approach — **verify Traefik TCP config feasibility as `.2`'s first sub-step** (a sub-spike). Fallback if infeasible: per-pod NodePort, or SFTPGo's built-in HTTPS/WebDAV-on-subdomain mode.
- **Live PoC** (SFTP login + write to `/data`) is `.2`'s first milestone — the deployment task *is* the proof-of-concept, so a separate spike-time PoC is intentionally deferred (no cluster/Docker was running at spike time).

### Open questions for `.2`/`.3` — RESOLVED during `.2` planning (2026-07-09)

- ~~Traefik TCP HostSNI routing for SSH on a shared port — feasible?~~ → **No.** SSH has no TLS SNI. Shared SFTPGo gateway (`.7`) chosen instead — routes by username on port 22.
- SFTPGo sidecar resource footprint — **~50–100 MB RAM idle**, ~256 MB under load. `sftp_enabled` is opt-in (billing-justified). Limits set to bound OOM risk.
- ~~Credential model: dedicated SFTP password per pod vs. reusing FluxVale session secrets~~ → **Dedicated per-pod SFTP passwords** (rotatable), registered in the gateway's PostgreSQL user DB.

## Scope
- Research each candidate (spike — read docs, maybe a proof-of-concept on local kind)
- Write decision doc at `docs/beads/fluxvale-vfz/fluxvale-vfz.1.md` (append to this file) with the chosen architecture + rationale
- Note any cross-epic dependencies (e.g. if Candidate C is chosen, hard-depend on `fluxvale-fhb.1`)

## Validation
- [x] Decision doc committed with a clear recommendation (Candidate A) + rationale + rejected alternatives — see Spike Decision (Outcome) above.
- [x] Cross-epic dependency noted: Candidate C was the only coupling path; rejecting it fully decouples `vfz` from `fhb` (epic docs updated).
- [ ] **Deferred to `.2`:** local-kind PoC (SFTP login + write to a pod's `/data`). No cluster/Docker was running at spike time, and the deployment task *is* the PoC, so it is carried into `.2`'s first milestone rather than duplicated here.

## References
- Parent epic: `fluxvale-vfz`
- Companion web file manager epic: `fluxvale-fhb`
- PikaPods SFTP model (reference UX): https://docs.pikapods.com/manage/files
- SFTPGo: https://github.com/sftpgo/sftpgo
- Storage class (RWO local-path): `docs/beads/fluxvale-m71/fluxvale-m71.15.md:22`
- Blocks: `fluxvale-vfz.2` (deployment)

## Completion
- **Status:** Done (decision made; PoC deferred to `.2`)
- **Claimed at:** 2026-07-08
- **Closed at:** 2026-07-08
- **Merged via:** PR #255 (https://github.com/fluxvale/fluxvale/pull/255) — pending review/merge
- **Outcome:** Selected **Candidate A (per-pod SFTPGo sidecar)** — only storage-compatible option on RWO `local-path` and a native SFTP fit. Candidates B (RWO kills it) and C (SSH-over-exec protocol mismatch; only coupling path to `fhb`) rejected. `vfz` and `fhb` confirmed fully decoupled → safe to run in parallel.
