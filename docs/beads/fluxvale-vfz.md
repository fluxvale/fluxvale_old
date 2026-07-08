# fluxvale-vfz — SFTP Gateway (power-user bulk file access for app pods)

**Type:** epic · **Priority:** P2 · **Status:** OPEN
**Parent:** — · **Children:** 6 (`.1`–`.6`)

## Goal
Provide SFTP access to app pod PVCs for users who need to transfer large media libraries (10s–100s of GB) impractical via web upload. PikaPods-style: per-pod credentials, enable in Pod Settings.

## Context
Companion to the Web File Manager epic (`fluxvale-fhb`). The web UI is the primary path (covers ~90% of the catalog, superior UX); SFTP is table-stakes parity with PikaPods for the bulk-media edge case (Kavita libraries, audiobook collections). Kept as a separate epic because:
- It targets a different user (power user comfortable with rclone/FileZilla)
- It has a distinct architecture (SFTP server, not platform-integrated UI)
- It's lower priority (P2) — most users will use the web UI

### PikaPods' model (the reference)
Per `docs.pikapods.com/manage/files`: enable SFTP per-pod → get hostname (e.g. `eager-beaver.pikapod.net`), username (`p9999`), random password → connect with any SFTP client (FileZilla/WinSCP/Cyberduck/rclone) → write to subfolders like `data`. Writes are scoped — users can only write to subfolders, not the container root.

RepoCloud only solves this via a separate "Platform Apps" tier (Coolify/Dokploy) with full root access and a dedicated IPv4 — a different product. FluxVale's managed multi-tenant model aligns with the PikaPods approach (platform-operated gateway, no root for users).

## Decisions

- **Architecture: DECIDED — Candidate A (per-pod SFTPGo sidecar).** Spike `fluxvale-vfz.1` closed 2026-07-08. A second SFTPGo container is added to each app pod's Deployment, sharing the `storage` volume (`app-data` PVC → `/data`). Chosen as the only option compatible with RWO `local-path` storage and a native fit for the SFTP streaming protocol. Rejected: Candidate B (shared gateway — RWO is node-pinned, would require migrating to RWX storage, out of scope); Candidate C (exec-backed — SSH-over-`kubectl exec` is a protocol mismatch; also the only option coupling this epic to `fhb`). Full rationale: `docs/beads/fluxvale-vfz/fluxvale-vfz.1.md`.
- **Parallelism: `vfz` and `fhb` are fully decoupled.** Candidate C was the only path sharing `fhb.1`'s `pods/exec` RBAC / `fhb.2`'s exec client. Choosing A removes all coupling — the two epics have completely independent architectures (`fhb` = exec-backed web ops; `vfz` = SFTPGo sidecar) and can run in true parallel. Recommended: run `fhb` (P1, primary path) as the lead; run `vfz` (P2) independently alongside it.
- **Auth model: per-pod credentials derived from pod ownership.** Only the pod's owner gets SFTP creds for that pod. Whether to reuse FluxVale session secrets or issue dedicated SFTP passwords is decided in `.3`.
- **Scope: full RW to the pod's `/data` dir.** No per-file permissions UI — SFTP users get read/write access to their pod's data directory, mirroring the web file manager's scope.
- **Subdomains: default `*.fluxvale.app`.** No custom-domain support for SFTP endpoints (that's `fluxvale-i2q.4`–`.6`, unrelated).

## Sub-task Breakdown
| Issue | Task | Layer | Deps |
|------|------|-------|------|
| `.1` | Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed — decision doc | design | — |
| `.2` | Gateway deployment + PVC wiring (per spike outcome) | backend | `.1` |
| `.3` | Auth integration: FluxVale identity → SFTP user model | backend | `.2` |
| `.4` | Credential provisioning API (generate/rotate/revoke per-pod SFTP creds) | backend | `.3` |
| `.5` | Pod Settings → SFTP tab UI (enable/disable, display creds, rotate) | frontend | `.4` |
| `.6` | Closeout: E2E + staging (rclone/FileZilla bulk transfer) + docs | closeout | `.2`–`.5` |

## Dependency graph
```
.1 ─> .2 ─> .3 ─> .4 ─> .5 ─> .6
```
Mostly linear — SFTP is more tightly coupled than the web UI (fewer parallelization seams). `.6` also gates on `.2` directly (gateway must exist for bulk-transfer testing).

## Scope

**In scope:**
- Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed
- Gateway deployment + PVC wiring
- FluxVale-auth-integrated credential model (per-pod creds derived from user identity)
- Credential provisioning API (generate/rotate/revoke)
- Pod Settings → SFTP tab UI
- Closeout: E2E bulk transfer test on staging (rclone/FileZilla)

**Out of scope:**
- Web file manager → `fluxvale-fhb`
- Custom domains for SFTP endpoints (use default `*.fluxvale.app` subdomains)
- Per-file permissions UI (SFTP users get full RW to their pod's data dir)
- Bandwidth/quotas → billing epic `fluxvale-bzf`

## Validation (epic-level)
A user can deploy Kavita, enable SFTP in Pod Settings, connect via rclone or FileZilla with the provisioned credentials, transfer a 10–50 GB ebook/comic library into `/data`, and have Kavita scan it successfully — all without FluxVale engineering involvement.

## References
- Companion epic (primary path): `fluxvale-fhb`
- Kavita seed (the app that needs bulk ingest): `fluxvale-br3`
- PikaPods SFTP model: https://docs.pikapods.com/manage/files
- Pod deploy orchestrator: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- RBAC: `infra/flux/rbac/platform-cluster-role.yaml`
- Credential bootstrapping epic (related but distinct — admin creds, not file access): `fluxvale-q1b`
