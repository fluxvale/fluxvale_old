# fluxvale-fhb.3 — Files Ash domain + JSON:API routes + pod-owner authz

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.2`

## Goal
Expose file operations over JSON:API under `/api/pods/:id/files/*` (list, download, upload, mkdir, rename, delete) with pod-owner-only authorization.

## Context
Third sub-task of the Web File Manager epic. Wraps the exec client (`.2`) in an Ash domain (or Pod actions) and exposes it via JSON:API for the frontend (`.4`–`.6`) to consume. This is the API contract that the frontend builds against.

## Decisions
- **Domain vs. Pod actions:** evaluate whether Files deserves its own Ash domain (`FluxVale.Files`) or lives as actions on the Pod resource. Lean toward a dedicated domain for separation, but follow the existing pattern (check how other pod-scoped resources are structured).
- **Routes:** RESTful under `/api/pods/:pod_id/files/*` — e.g. `GET /files?path=`, `GET /files/download?path=`, `POST /files/upload`, `POST /files/mkdir`, `PATCH /files/move`, `DELETE /files?path=`. The `path` query/body param scopes within the pod's `/data`.
- **Authz:** reuse the existing pod-ownership check (the same one that gates Pod deploy/stop/destroy). Only the pod's owner can call these endpoints. Return 403 (not 404) for non-owners to match existing behavior.
- **Pagination:** the list endpoint must paginate large directories (e.g. 100 entries per page) to avoid memory bloat on huge media dirs.
- **Upload size limits:** enforce a per-request max (configurable), but the chunking protocol in `.6` handles files larger than that.

## Scope
- Ash domain or Pod actions for file ops
- JSON:API routes under `/api/pods/:pod_id/files/*`
- Pod-owner authz on every route
- Pagination on list
- Bruno collection covering all endpoints + the 403 case

## Validation
- Bruno: list/download/upload/mkdir/rename/delete all succeed as owner
- Bruno: all return 403 as non-owner
- Round-trip: upload → list → download → checksums match
- List pagination works on a dir with 500+ entries

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `fluxvale-fhb.2` (exec client)
- Blocks: `fluxvale-fhb.4`, `.5`, `.6` (frontend)
- Pod resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- Existing pod-owner authz pattern: see Pod actions
- JSON:API arg pitfall (`public?: true`): `apps/platform/AGENTS.md`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
