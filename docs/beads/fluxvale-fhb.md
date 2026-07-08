# fluxvale-fhb — Web File Manager (in-platform file UX for app pods)

**Type:** epic · **Priority:** P1 · **Status:** CLOSED (superseded — see Closure below)
**Parent:** — · **Children:** 7 (`.1` shipped; `.2`–`.7` superseded)

## ⚠️ Closure — Superseded by SFTPGo WebClient (`fluxvale-vfz`)

**Closed 2026-07-08.** A spike found that SFTPGo — already chosen for the SFTP epic (`fluxvale-vfz`) — ships a **WebClient**: a full browser file manager (upload/download/rename/delete/mkdir, plus sharing, 2FA, SHA-256 integrity that `fhb` never scoped) that authenticates via **OIDC SSO** through Authentik (no separate password). For the real scope — *media apps without their own uploader (Kavita/Komga/Audiobookshelf), opt-in only* — it rides free on `vfz`'s per-pod SFTPGo sidecar + the auth/credential work (`vfz.3`/`.4`) that SFTP requires anyway. Building `fhb`'s exec-based manager would duplicate a capability SFTPGo already provides.

**Outcome:**
- `.1` (pods/exec ClusterRole, **PR #257**) — **shipped and retained.** Least-privilege, inert, harmless; not reverted.
- `.2`–`.7` — **not built (superseded).** File access for media apps will be delivered via the `vfz` epic (SFTPGo: web + SFTP from one sidecar).
- `vfz` to be re-prioritized/handled in a separate session.

**Trade accepted:** SFTPGo WebClient can't be cleanly iframed (OIDC + third-party-cookie blockers), so the UX is redirect+SSO (separate per-pod URL, no second login) rather than natively embedded in FluxVale. For an opt-in media-app feature that trade beat ~5 greenfield tasks (exec client + Files domain + custom frontend). Resumable/chunked web upload is unconfirmed in WebClient, but bulk media is SFTP's job anyway.

Full rationale is also in `bd comment` on this epic and each closed child. The original plan below is retained for history.

## Goal
Let users browse, upload, download, and manage files in their app pod's PVC through a web UI integrated into FluxVale — eliminating SFTP for the common case and unblocking all "bring-your-own-files" catalog apps (Kavita, Komga, Audiobookshelf).

## Context
The target FluxVale customer is the "wants open-source apps, won't get their hands dirty" user for whom even SFTP is too much friction. A first-class web file manager is a genuine competitive differentiator — neither PikaPods (SFTP only) nor RepoCloud-managed (nothing) offers one.

### How this epic came about
Surfaced during ActualBudget catalog planning (`fluxvale-0t1.8`): Kavita is scan-based (Plex-style) and effectively unusable without a file-ingest path. A thorough search confirmed FluxVale has **no** file-ingest mechanism today — no upload endpoint, no SFTP, no `kubectl exec` for users (the platform SA's ClusterRole lacks `pods/exec`). The Kavita seed task (`fluxvale-br3`) already flagged this, referencing a "FluxVale volume management feature" as an unresolved dependency — but that feature had no beads issue. This epic is that feature.

### Competitive landscape
| Platform | File-ingest for managed tier |
|----------|------------------------------|
| PikaPods | SFTP gateway (docs.pikapods.com/manage/files) |
| RepoCloud (managed) | None |
| RepoCloud (platform tier) | Full root access (different product) |
| **FluxVale (target)** | **Web UI (this epic)** + SFTP (`fluxvale-vfz`) |

### Scope split vs the SFTP epic
The web UI covers ~90% of the catalog (small/medium files, configs, backup restores). Bulk media libraries (10s–100s of GB) are impractical via web upload and are handled by the companion SFTP Gateway epic (`fluxvale-vfz`, P2). This epic is the primary path; SFTP is table-stakes parity for the power-user niche.

## Decisions

- **Architecture: build into FluxVale itself (option B)**, not Filebrowser sidecar (option A). Chosen for superior integrated UX: unified FluxVale session auth, discoverable from the Pod detail page, single codebase, works from mobile. The sidecar approach was rejected because Filebrowser has its own auth system and feels like a separate product.
- **Backend mechanism: `kubectl exec` into the app pod.** Each file operation runs via exec against the running app container, which already has the PVC mounted at `/data`. Requires adding `pods/exec` to the platform ClusterRole (`.1`). Alternative (a separate gateway pod mounting PVCs) rejected as over-engineering for the MVP.
- **Authz: pod-owner-only.** Reuses the existing pod ownership model — only the user who owns a pod can access its files. No new auth system.
- **Upload chunking protocol: TBD in `.6`.** Evaluate `tus` vs custom chunking during implementation; the task owner decides based on reliability/complexity tradeoff.
- **No file previewers in scope.** Image/video/PDF preview deferred to a future enhancement — the MVP is browse/upload/download/manage only.
- **SFTP epic (`fluxvale-vfz`) is fully decoupled — confirmed by `vfz.1` spike (2026-07-08).** The SFTP spike chose Candidate A (per-pod SFTPGo sidecar), rejecting the exec-backed option (C) that would have shared this epic's `pods/exec` RBAC and exec client. `fhb` and `vfz` now have completely independent architectures and can run in true parallel. No coordination needed on `.1`/`.2`.

## Sub-task Breakdown
> **Status:** `.1` ✓ shipped (PR #257); `.2`–`.7` ✗ superseded — not built (see Closure above).

| Issue | Task | Layer | Deps |
|------|------|-------|------|
| `.1` | RBAC enabler: add `pods/exec` to platform ClusterRole | backend | — |
| `.2` | K8s exec file-ops client (ls/stream-upload/stream-download/mkdir/rename/delete) | backend | `.1` |
| `.3` | Files Ash domain + JSON:API routes + pod-owner authz | backend | `.2` |
| `.4` | Web: file browser (list, navigate, breadcrumbs, tree/list view) | frontend | `.3` |
| `.5` | Web: file operations (download, delete, rename, mkdir) | frontend | `.3` |
| `.6` | Web: upload UX (drag-drop multi-file + chunked/resumable uploads) | frontend | `.3` |
| `.7` | Closeout: E2E + staging verification vs Kavita's PVC + docs | closeout | `.4`–`.6` |

## Dependency graph
```
.1 ─> .2 ─> .3 ─┬─> .4 ─┐
                ├─> .5 ─┼─> .7
                └─> .6 ─┘
```

**Sequencing seam:** `.1`–`.3` ship as one backend PR (Bruno-verifiable); `.4`–`.6` consume the API in parallel; `.7` closes out.

## Scope

**In scope:**
- Backend: `pods/exec` RBAC, K8s exec file-ops client, Files Ash domain + JSON:API + pod-owner authz
- Frontend: file browser, file operations (download/delete/rename/mkdir), drag-drop + chunked/resumable upload UX
- Closeout: E2E on staging against a real app's PVC (Kavita)

**Out of scope:**
- SFTP gateway → `fluxvale-vfz`
- Per-app file previewers (image/video/PDF preview) → future enhancement
- File versioning / history → future
- Shared/cross-pod volumes → not supported by current architecture (RWO local-path PVCs)

## Validation (epic-level)
A user can deploy Kavita, open the file manager from the Pod detail page, drag-drop a comic/ebook library into `/data`, trigger a Kavita library scan, and read the media — all through the FluxVale web UI, no SFTP client required.

## References
- Kavita seed with unresolved volume-mgmt dependency: `docs/beads/fluxvale-br3.md:54,89`
- ActualBudget catalog task where this gap surfaced: `fluxvale-0t1.8`
- Launch catalog epic: `fluxvale-0t1`
- Companion SFTP epic: `fluxvale-vfz`
- Pod deploy orchestrator: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:188-236`
- Platform ClusterRole (needs `pods/exec`): `infra/flux/rbac/platform-cluster-role.yaml`
- Pod detail page (entry point for the file browser): `apps/web/src/pages/pods/[id].tsx`
