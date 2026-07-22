# fluxvale-vfz — File access for app pods (SFTP + web file manager)

**Type:** epic · **Priority:** P0 · **Status:** OPEN
**Parent:** — · **Children:** 7 (`.1`–`.7`)

## Goal
Provide file access to app pod PVCs for media-library apps (Kavita, Komga, Audiobookshelf) that need to ingest user files. Two surfaces from one SFTPGo sidecar: **SFTP** (bulk transfer via rclone/FileZilla for 10s–100s of GB) and **WebClient** (browser file manager — browse/upload/download/rename/share — via OIDC SSO through Authentik). PikaPods-style: per-pod credentials, enable in Pod Settings.

> **Scope shift (2026-07-08):** This epic now owns the **web file UX** surface for media apps, absorbed from the superseded `fluxvale-fhb` epic (closed). SFTPGo's built-in WebClient replaces the planned exec-backed custom file manager — see Decisions below.

## Context
File access for app pods. Media-library apps (Kavita, Komga, Audiobookshelf) are scan-based (Plex-style) and unusable without a file-ingest path. This epic delivers that path via a single SFTPGo sidecar that serves two surfaces: SFTP (bulk transfer for power users) and WebClient (browser file manager for everyday use). The WebClient authenticates via OIDC SSO through Authentik — no separate password.

Originally scoped as bulk-SFTP-only with a companion `fluxvale-fhb` epic owning the web file manager. That split was eliminated on 2026-07-08: `fhb` was closed as superseded because SFTPGo's WebClient already provides a full browser file manager (upload/download/rename/delete/mkdir, plus sharing, 2FA, SHA-256 integrity) that authenticates via OIDC. Building a parallel exec-backed file manager would duplicate a capability SFTPGo ships for free. Full rationale: `docs/beads/fluxvale-fhb.md` (Closure section).

**Why SFTPGo's WebClient won out over a custom build:**
- File access only makes sense for media apps (the ones that ingest user libraries). Non-media apps have their own import mechanisms or use a database — no filesystem access needed. The WebClient rides free on the per-pod SFTPGo sidecar that SFTP requires anyway, so it covers 100% of apps that need file access at zero additional cost.
- Richer than the planned custom build (sharing, 2FA, ZIP download, i18n out of the box).
- Trade accepted: the WebClient is a separate SFTPGo-served URL (redirect + OIDC SSO), not natively embedded in the FluxVale SPA. OIDC + third-party-cookie blockers make iframing unreliable. For an opt-in media-app feature, that beat ~5 greenfield tasks.

### PikaPods' model (the reference)
Per `docs.pikapods.com/manage/files`: enable SFTP per-pod → get hostname (e.g. `eager-beaver.pikapod.net`), username (`p9999`), random password → connect with any SFTP client (FileZilla/WinSCP/Cyberduck/rclone) → write to subfolders like `data`. Writes are scoped — users can only write to subfolders, not the container root.

RepoCloud only solves this via a separate "Platform Apps" tier (Coolify/Dokploy) with full root access and a dedicated IPv4 — a different product. FluxVale's managed multi-tenant model aligns with the PikaPods approach (platform-operated gateway, no root for users).

## Decisions

- **Architecture: DECIDED — Candidate A (per-pod SFTPGo sidecar) + shared gateway (refined 2026-07-09).** Spike `fluxvale-vfz.1` closed 2026-07-08 choosing Candidate A (sidecar, for RWO-safe PVC access). During `.2` planning, a sub-spike found Traefik HostSNI can't multiplex SSH on a shared port (no TLS SNI in SSH). The architecture was **refined to gateway + sidecar**: a shared SFTPGo gateway (`.7`) routes by username on port 22, proxying to each pod's sidecar via SFTPGo's native SFTP-backend feature. The gateway does NOT mount PVCs — it proxies via SFTP, so the spike's Candidate B rejection reason (RWO node-pinning) doesn't apply. Both gateway and sidecar use SFTPGo Community (AGPLv3). Full rationale: `docs/beads/fluxvale-vfz/fluxvale-vfz.1.md` + `docs/beads/fluxvale-vfz/fluxvale-vfz.7.md`.
- **WebClient absorption (2026-07-08): `fhb` superseded; this epic now owns web file UX.** SFTPGo ships a browser-based WebClient (upload/download/rename/delete/mkdir + sharing/2FA/integrity) that authenticates via OIDC SSO through Authentik. Since file access only matters for media apps (which get the SFTPGo sidecar anyway), the WebClient covers 100% of the file-access need at zero additional per-pod cost. The exec-backed custom file manager (`fhb`) was closed as redundant — building it would duplicate SFTPGo's built-in capability. `fhb.1` (pods/exec RBAC, PR #257) shipped and retained (inert/harmless); `.2`–`.7` not built.
- **Auth model: per-pod credentials on the gateway + OIDC SSO for WebClient.** SFTP uses per-pod username/password pairs registered in the shared gateway's user DB (PostgreSQL). Each gateway user has an SFTP-backend config pointing to the pod's sidecar. The WebClient uses OIDC SSO through Authentik on the gateway (no separate browser password). Credential lifecycle decided in `.3`/`.4`.
- **Scope: full RW to the pod's `/data` dir.** No per-file permissions UI — both SFTP and WebClient users get read/write access to their pod's data directory.
- **Subdomains: default `*.fluxvale.app`.** No custom-domain support for SFTP/WebClient endpoints (that's `fluxvale-i2q.4`–`.6`, unrelated).
- **OOM risk mitigation: bulk via SFTP, not WebClient uploads.** SFTPGo has a known memory-growth-during-upload issue ([#1735](https://github.com/drakkan/sftpgo/issues/1735)). Bulk media ingest (10s–100s of GB) routes through SFTP (rclone/FileZilla), not WebClient browser uploads. WebClient handles browsing + light file management; the workload that triggers OOM stays on the SFTP path.

## Sub-task Breakdown
| Issue | Task | Layer | Deps |
|------|------|-------|------|
| `.1` | Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed — decision doc | design | — |
| `.2` | Per-pod SFTPGo sidecar deployment + PVC wiring (`sftp_enabled`) | backend | `.1` |
| `.7` | Shared SFTPGo gateway (port 22, SFTP-backend routing) + WebClient exposure | backend | `.2` |
| `.3` | Auth integration: FluxVale identity → gateway SFTP users + WebClient OIDC SSO | backend | `.7` |
| ~~`.4`~~ | ~~Credential provisioning API~~ — **superseded 2026-07-22**, split into `.10`/`.11`/`.12` for reviewability | — | — |
| `.10` | Credential API surface (Ash actions + JSON:API routes + tests) | backend | `.3` |
| `.11` | Wire SFTP creds into pod deploy/teardown lifecycle | backend | `.10` |
| `.12` | Sidecar admin-env manifest + Bruno smoke collection | backend | `.10` |
| `.5` | Pod Settings → SFTP/WebClient tab UI (enable/disable, display creds, rotate, WebClient link) | frontend | `.10` |
| `.9` | WebClient OIDC multi-pod access design spike | design | `.7` |
| `.6` | Closeout: E2E + staging (rclone/FileZilla bulk transfer + WebClient browse) + docs | closeout | `.2`, `.5`, `.7`, `.11`, `.12` |

## Dependency graph
```
.1 ─> .2 ─> .7 ─> .3 ─> .10 ─> .11 ─┐
                          └> .12 ───┼─> .6
                .10 ─> .5 ──────────┘
```
`.2` (sidecar) and `.7` (gateway) form the deployment layer; `.3` ships the SftpGo client; `.10`–`.12` decompose the credential surface (API → lifecycle wiring → manifest+Bruno). `.5` (UI) gates on `.10`'s routes alone. `.6` (closeout) gates on `.5`, `.11`, and `.12` (end-to-end needs all three). `.9` is a parallel WebClient design spike.

> **Split rationale (2026-07-22):** `.4` was a ~1000-line PR spanning API surface, deploy/teardown lifecycle edits, sidecar manifest, and Bruno. Decomposed along the API/lifecycle/manifest seams so each PR is independently reviewable and green (all mock-stubbed; end-to-end only matters at the `.6` staging closeout). `.10` unblocks `.5` (UI) immediately.

## Scope

**In scope:**
- Architecture spike: per-pod SFTPGo sidecar vs shared gateway vs exec-backed
- Per-pod SFTPGo sidecar deployment + PVC wiring (`.2`)
- Shared SFTPGo gateway (port 22, SFTP-backend routing) + WebClient exposure (`.7`)
- FluxVale-auth-integrated credential model (per-pod SFTP creds on gateway + WebClient OIDC SSO)
- Credential provisioning API (generate/rotate/revoke)
- Pod Settings → SFTP/WebClient tab UI
- Closeout: E2E bulk transfer test on staging (rclone/FileZilla) + WebClient browse verification

**Out of scope:**
- Custom domains for SFTP/WebClient endpoints (use default `*.fluxvale.app` subdomains)
- Per-file permissions UI (both SFTP and WebClient users get full RW to their pod's data dir)
- Bandwidth/quotas → billing epic `fluxvale-bzf`
- WebClient theming/branding (SFTPGo ships light/dark themes; custom FluxVale branding is a future enhancement)

## Validation (epic-level)
A user can deploy Kavita, enable file access in Pod Settings, and:
- **Bulk transfer (SFTP):** connect via rclone or FileZilla with provisioned credentials, transfer a 10–50 GB ebook/comic library into `/data`, and have Kavita scan it successfully.
- **Browser file management (WebClient):** open the WebClient URL (authenticated via Authentik OIDC SSO — no separate login), browse `/data`, upload/rename/delete files, and create shares.

All without FluxVale engineering involvement.

## References
- Superseded epic (web file manager, closed 2026-07-08): `fluxvale-fhb` — `docs/beads/fluxvale-fhb.md`
- Kavita seed (the app that needs bulk ingest): `fluxvale-br3`
- PikaPods SFTP model: https://docs.pikapods.com/manage/files
- SFTPGo docs: https://docs.sftpgo.com/
- SFTPGo SFTP backend (gateway→sidecar proxying): https://docs.sftpgo.com/enterprise/sftpfs/
- SFTPGo WebClient docs: https://docs.sftpgo.com/enterprise/web-interfaces/
- SFTPGo OOM issue (bulk-upload risk, mitigated by routing bulk via SFTP): https://github.com/drakkan/sftpgo/issues/1735
- Traefik TCP + SSH (HostSNI infeasible — why we need the gateway): https://community.traefik.io/t/use-sslh-behind-traefik/6309
- Pod deploy orchestrator: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- RBAC: `infra/flux/rbac/platform-cluster-role.yaml`
- Credential bootstrapping epic (related but distinct — admin creds, not file access): `fluxvale-q1b`
