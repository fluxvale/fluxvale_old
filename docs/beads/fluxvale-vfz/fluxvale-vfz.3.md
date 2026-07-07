# fluxvale-vfz.3 — Auth integration: FluxVale identity to SFTP user model

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.2`

## Goal
Map FluxVale user identity to SFTP accounts, so per-pod SFTP credentials are derived from pod ownership (only the pod's owner gets SFTP access).

## Context
Third sub-task of the SFTP Gateway epic. Now that the gateway exists (`.2`), this task defines how FluxVale knows *who* is allowed to SFTP into *which* pod. PikaPods issues per-pod credentials (username like `p9999`, random password) — FluxVale should match that model but integrate with the existing FluxVale user/session system.

## Decisions
- **Per-pod credentials, not global user accounts.** Each pod gets its own SFTP username/password pair. The pod owner is the only one who can retrieve them (via `.5` UI).
- **Dedicated SFTP passwords, not session reuse.** FluxVale session tokens are short-lived and not suitable for SFTP auth. Issue dedicated per-pod SFTP passwords (rotatable).
- **Credential storage:** K8s Secret in the pod's namespace (consistent with the existing `app-env` secret pattern). Reference via the gateway's auth backend.

## Scope
- Define the FluxVale-identity → SFTP-user mapping
- Implement the auth backend integration (SFTPGo's external auth, or whatever the chosen gateway supports)
- Verify only the pod owner can auth

## Validation
- SFTP login with provisioned creds succeeds
- SFTP login with wrong/revoked creds fails
- Non-owner cannot retrieve creds (authz at the API level, tested in `.4`)

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.2` (gateway deployed)
- Blocks: `fluxvale-vfz.4` (credential API)
- PikaPods model (reference): https://docs.pikapods.com/manage/files
- Existing K8s Secret pattern: `apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
