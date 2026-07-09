# fluxvale-vfz.3 — Auth integration: FluxVale identity → SFTP user model + WebClient OIDC SSO

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.7`

## Goal
Map FluxVale user identity to SFTP accounts on the shared gateway (`.7`) and wire WebClient OIDC SSO, so per-pod file access (both SFTP and browser) is derived from pod ownership (only the pod's owner gets access).

## Context
Fourth-layer task of the file-access epic. Now that the shared gateway exists (`.7`), this task defines how FluxVale knows *who* is allowed to access *which* pod — for both surfaces: SFTP (per-pod credentials on the gateway) and WebClient (browser file manager via OIDC SSO). PikaPods issues per-pod credentials (username like `p9999`, random password) — FluxVale matches that model for SFTP but integrates the WebClient with the existing Authentik OIDC session.

**Two auth surfaces, one gateway:**
- **SFTP:** per-pod username/password pairs registered in the gateway's user DB (PostgreSQL). Each user has an SFTP-backend config pointing to the pod's sidecar. Rotatable, dedicated — not session reuse.
- **WebClient:** OIDC SSO through Authentik on the gateway — no separate browser password. SFTPGo supports OIDC ([docs](https://docs.sftpgo.com/enterprise/web-interfaces/)); the user logs into FluxVale (Authentik), and the WebClient trusts the same session. Community precedent for SFTPGo + Authentik exists ([discussion #1516](https://github.com/drakkan/sftpgo/discussions/1516)).

## Decisions
- **Per-pod credentials for SFTP, registered on the gateway.** Each SFTP-enabled pod gets a username/password pair in the gateway's user DB. The gateway user's SFTP-backend config points to the pod's sidecar. The pod owner is the only one who can retrieve the creds (via `.5` UI).
- **Dedicated SFTP passwords, not session reuse.** FluxVale session tokens are short-lived and not suitable for SFTP auth. Issue dedicated per-pod SFTP passwords (rotatable).
- **WebClient via OIDC SSO, no separate password.** The browser file manager authenticates through Authentik OIDC on the gateway — the user is already logged into FluxVale, so the WebClient session is seamless (redirect + SSO, no second login).
- **Credential storage:** SFTP passwords stored in the gateway's PostgreSQL user DB (encrypted via SFTPGo's KMS config). SFTP password generation/rotation calls the gateway's REST API. WebClient relies on OIDC tokens, not stored passwords.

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
- Depends on: `fluxvale-vfz.7` (shared gateway deployed + WebClient IngressRoute)
- Blocks: `fluxvale-vfz.4` (credential API)
- PikaPods model (reference): https://docs.pikapods.com/manage/files
- SFTPGo WebClient + OIDC docs: https://docs.sftpgo.com/enterprise/web-interfaces/
- SFTPGo + Authentik community reference: https://github.com/drakkan/sftpgo/discussions/1516
- SFTPGo REST admin API (user/credential management): https://docs.sftpgo.com/latest/rest-api/

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
