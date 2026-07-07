# fluxvale-vfz.5 — Pod Settings → SFTP tab UI (enable/disable, display creds, rotate)

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.4`

## Goal
New SFTP tab in Pod Settings (`apps/web`): toggle SFTP on/off per pod, display hostname/username/password (masked, copy-to-clipboard), rotate password, revoke. Matches PikaPods' "Pod Settings > SFTP tab" UX.

## Context
Fifth sub-task of the SFTP Gateway epic. The user-facing surface for the credential API (`.4`). This is what makes SFTP discoverable — without it, users would never know the feature exists.

## Decisions
- **Password masked by default** with a "reveal" toggle (eye icon). Copy-to-clipboard button.
- **Connection details block:** hostname, port (22 or non-standard), username, password — formatted for easy copy into FileZilla/rclone.
- **Confirm-on-disable:** revoking SFTP shows a confirm modal warning that in-flight transfers will drop.
- **Status indicator:** shows whether SFTP is enabled for this pod at a glance.

## Scope
- New SFTP tab/section in Pod Settings
- Enable/disable toggle, credential display, rotate button
- Consumes credential API from `.4`
- Playwright E2E covering enable/display/rotate/reveal/revoke flows

## Validation
- Playwright: enable shows creds; password masked until reveal; rotate changes the password; revoke disables login
- Copy-to-clipboard works
- Confirm modal on disable

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.4` (credential API)
- Blocks: `fluxvale-vfz.6` (closeout)
- PikaPods SFTP tab (reference UX): https://docs.pikapods.com/manage/files
- Pod detail page (where settings live): `apps/web/src/pages/pods/[id].tsx`
- Existing pod settings components: `apps/web/src/features/pods/components/`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
