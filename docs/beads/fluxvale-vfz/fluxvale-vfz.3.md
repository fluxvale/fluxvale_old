# fluxvale-vfz.3 — Auth integration: FluxVale identity → SFTP user model + WebClient OIDC SSO

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.2`

## Goal
Map FluxVale user identity to SFTP accounts and wire WebClient OIDC SSO, so per-pod file access (both SFTP and browser) is derived from pod ownership (only the pod's owner gets access).

## Context
Third sub-task of the file-access epic. Now that the gateway exists (`.2`), this task defines how FluxVale knows *who* is allowed to access *which* pod — for both surfaces: SFTP (per-pod credentials) and WebClient (browser file manager, absorbed from superseded `fhb`). PikaPods issues per-pod credentials (username like `p9999`, random password) — FluxVale matches that model for SFTP but integrates the WebClient with the existing Authentik OIDC session.

**Two auth surfaces, one SFTPGo instance:**
- **SFTP:** per-pod username/password pairs (rotatable, dedicated — not session reuse).
- **WebClient:** OIDC SSO through Authentik — no separate browser password. SFTPGo supports OIDC ([docs](https://docs.sftpgo.com/enterprise/web-interfaces/)); the user logs into FluxVale (Authentik), and the WebClient trusts the same session. Community precedent for SFTPGo + Authentik exists ([discussion #1516](https://github.com/drakkan/sftpgo/discussions/1516)).

## Decisions
- **Per-pod credentials for SFTP, not global user accounts.** Each pod gets its own SFTP username/password pair. The pod owner is the only one who can retrieve them (via `.5` UI).
- **Dedicated SFTP passwords, not session reuse.** FluxVale session tokens are short-lived and not suitable for SFTP auth. Issue dedicated per-pod SFTP passwords (rotatable).
- **WebClient via OIDC SSO, no separate password.** The browser file manager authenticates through Authentik OIDC — the user is already logged into FluxVale, so the WebClient session is seamless (redirect + SSO, no second login).
- **Credential storage:** K8s Secret in the pod's namespace (consistent with the existing `app-env` secret pattern). SFTP passwords stored; WebClient relies on OIDC tokens, not stored passwords.

## Scope
- Define the FluxVale-identity → SFTP-user mapping (SFTP path)
- Implement SFTPGo's OIDC integration with Authentik (WebClient path)
- Verify only the pod owner can auth via both SFTP and WebClient

## Validation
- SFTP login with provisioned creds succeeds
- SFTP login with wrong/revoked creds fails
- WebClient loads via OIDC SSO (no separate login prompt after FluxVale session)
- Non-owner cannot retrieve creds or access WebClient (authz at the API level, tested in `.4`)

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.2` (gateway deployed + WebClient IngressRoute)
- Blocks: `fluxvale-vfz.4` (credential API)
- PikaPods model (reference): https://docs.pikapods.com/manage/files
- SFTPGo WebClient + OIDC docs: https://docs.sftpgo.com/enterprise/web-interfaces/
- SFTPGo + Authentik community reference: https://github.com/drakkan/sftpgo/discussions/1516
- Existing K8s Secret pattern: `apps/platform/lib/flux_vale/clients/k8s/resources/secret.ex`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
