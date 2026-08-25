# fluxvale-vfz.6 — Closeout: E2E + staging (rclone/FileZilla bulk transfer) + docs

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-vfz` · **Depends on:** `fluxvale-vfz.2`, `.5`

## Goal
Validate the full SFTP bulk-transfer flow end-to-end on staging with rclone and FileZilla, and publish user-facing + internal docs.

## Context
Final sub-task of the SFTP Gateway epic. The gateway (`.2`), auth (`.3`), credential API (`.4`), and UI (`.5`) are merged; this task proves the full path works for the actual use case it was built for — bulk media library ingest that's impractical via the web UI.

## Decisions
- **Test target: Kavita** (same as the web file manager closeout, `fluxvale-fhb.7`). Deploy, enable SFTP, transfer a real 10–50 GB ebook/comic library, scan, verify.
- **Test with both rclone** (CLI, scripted, tests resume) **and FileZilla** (GUI, tests the casual-user path).
- **Docs:** user-facing SFTP setup guide (clients, connection steps, recommended clients per OS) + AGENTS.md note on the SFTP architecture.

## Scope
- Deploy Kavita on staging
- Enable SFTP via Pod Settings UI
- Transfer a 10–50 GB library via rclone (with interruption/resume test)
- Transfer via FileZilla
- Verify Kavita scans the library and media is readable
- Write user-facing SFTP setup docs
- Update AGENTS.md

## Validation
- rclone bulk transfer completes; resume works after mid-transfer interruption
- FileZilla transfer completes for a casual user
- Files land in `/data` and Kavita scans them successfully
- Docs published

## References
- Parent epic: `fluxvale-vfz`
- Depends on: `fluxvale-vfz.2` (gateway), `.5` (UI)
- Kavita seed: `fluxvale-br3`
- rclone SFTP docs: https://rclone.org/sftp/
- Companion web file manager closeout (same test target): `fluxvale-fhb.7`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
