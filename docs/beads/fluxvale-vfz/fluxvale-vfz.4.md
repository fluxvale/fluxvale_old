# fluxvale-vfz.4 — Credential provisioning API (generate/rotate/revoke per-pod SFTP creds)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.3`

## Goal
Backend API for the per-pod SFTP credential lifecycle: generate new creds, rotate the password, revoke access. JSON:API routes under `/api/pods/:id/sftp`.

## Context
Fourth sub-task of the SFTP Gateway epic. The auth model (`.3`) defines *how* creds work; this task exposes the CRUD operations over an API so the UI (`.5`) can drive them. Mirrors the existing Pod lifecycle actions (deploy/stop/start/destroy) as a pattern.

## Decisions
- **Routes:** `POST /api/pods/:id/sftp/enable` (generate initial creds), `POST /api/pods/:id/sftp/rotate` (new password), `POST /api/pods/:id/sftp/disable` (revoke). `GET /api/pods/:id/sftp` returns current status (enabled/disabled, hostname, username — **not** the password on GET; password only returned on enable/rotate).
- **Authz:** pod-owner-only (same as Pod lifecycle actions).
- **Secret storage:** K8s Secret, base64-encoded password, in the pod's namespace.

## Scope
- Ash actions or a small SftpCredentials domain
- JSON:API routes under `/api/pods/:id/sftp/*`
- K8s Secret write/read integration
- Bruno collection covering enable/rotate/disable/get + 403 case

## Validation
- Bruno: enable returns hostname/username/password; rotate returns new password (old one stops working); disable revokes (SFTP login fails)
- Non-owner gets 403 on all routes
- GET does not leak the password

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.3` (auth model)
- Blocks: `fluxvale-vfz.5` (UI)
- Pod lifecycle actions (pattern reference): `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- K8s Secret client: `apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
