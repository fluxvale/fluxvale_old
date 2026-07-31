# fluxvale-vfz.10 — Credential API surface (Ash actions + JSON:API routes + tests)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.3` · **Supersedes:** `fluxvale-vfz.4`

## Goal
Ash actions for the per-pod SFTP credential lifecycle (`enable`/`rotate`/`disable` + status) exposed over JSON:API, with Mimic unit tests. This is the **API surface** split out of the superseded `fluxvale-vfz.4` — it does NOT wire credentials into the pod deploy/teardown pipeline (that is `fluxvale-vfz.11`) nor touch the sidecar manifest (that is `fluxvale-vfz.12`).

## Context
First sub-task of the credential split (replaces `fluxvale-vfz.4`). Builds directly on the `FluxVale.Clients.SftpGo` REST client shipped in `fluxvale-vfz.3` (`apps/platform/lib/flux_vale/clients/sftp_go.ex`) and reuses the K8s `Secret` client (`apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`). Unblocks `fluxvale-vfz.5` (the Pod Settings SFTP tab UI) — the frontend can integrate against these routes while the lifecycle wiring (`.11`) lands separately.

## Decisions
- **Routes** (under the existing `/api/json` prefix — note the `/json/`, omitted in the original `.4` doc): `PATCH /api/json/pods/:id/sftp/enable`, `PATCH .../sftp/rotate`, `PATCH .../sftp/disable`, plus a status read. Model on the existing pod lifecycle routes (`pod.ex:85-89` `patch :deploy/stop/start`).
- **Status endpoint shape is an open design question:** AshJsonApi expects `get`/`index` on a resource, not a custom-action GET. Decide whether to (a) fold status into the `enable` action response, or (b) add a custom route type. Resolve in this task's planning.
- **Actions are synchronous `after_action`** (like `:stop`/`:start` at `pod.ex:320-374`), NOT AshOban triggers — credential create/rotate are fast REST calls.
- **Authz:** pod-owner-only (same policy as Pod lifecycle actions).
- **Credential storage:** K8s Secret (base64-encoded password) in the pod's namespace, named e.g. `app-sftp-creds` (parallel to `app-env`). Reuse `Secret.create/4`, `Secret.get_data/3`, `Secret.delete/3` — no new K8s client module.
- **SFTPGo user id persistence:** `SftpGo.delete_user/2` takes the numeric id. Decide whether to (a) store it in the cred Secret, or (b) look up by deterministic `gateway_username/1` (`p<id8>`). Resolve in planning.

## Scope
**In scope:**
- 3-4 new `update` actions on `pod.ex` (`enable_sftp`/`rotate_sftp`/`disable_sftp` + status)
- JSON:API route lines in the `routes do` block (no router/controller edits — pure Ash DSL)
- K8s Secret write/read for credentials (reuse existing `Secret` module)
- Mimic unit tests for each action (happy path, error propagation, authz/403)
- `Mimic.copy(FluxVale.Clients.SftpGo)` in `test/test_helper.exs`
- `types.ts` regen IF new public attributes are added

**Out of scope (deferred):**
- Pod deploy-path provisioning / teardown deletion → `fluxvale-vfz.11`
- Sidecar admin-env manifest injection → `fluxvale-vfz.12`
- Bruno smoke collection → `fluxvale-vfz.12`

## Validation
- Unit tests pass with `SftpGo` + `Secret` stubbed via Mimic
- Non-owner gets 403 on all routes
- Status read does not leak the password
- `mix precommit` clean; coverage does not regress below the 96.27% baseline
- `types.ts` regenerated (offline) if public attrs added; no staleness

## References
- Parent epic: `fluxvale-vfz`
- Supersedes: `fluxvale-vfz.4`
- Depends on: `fluxvale-vfz.3` (SftpGo client)
- Blocks: `fluxvale-vfz.5` (UI), `fluxvale-vfz.11`, `fluxvale-vfz.12`
- Pod lifecycle actions (pattern): `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:320-374`
- SftpGo client: `apps/platform/lib/flux_vale/clients/sftp_go.ex`
- K8s Secret client: `apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-22
- **Closed at:** 2026-07-22
- **Merged via:** PR #317
- **Outcome:** Added 3 JSON:API PATCH endpoints (enable/rotate/disable) for per-pod SFTP credential lifecycle on the Pod resource. Credentials returned via action metadata; SFTPGo user-id + passwords stored in K8s `app-sftp-creds` Secret. 10 Mimic unit tests; coverage 96.8%. Unblocks vfz.5 (UI).
