# beads Task: 7sz — SFTPGo operator runbook

## Goal
Add an "SFTPGo operator runbook" subsection to the root `AGENTS.md` Infra section, capturing the three non-obvious SFTPGo facts that cost the vfz.7 session research rounds, so the next epic tasks (vfz.3 OIDC/auth, vfz.4 credential-provisioning API) don't rediscover them.

## Context
Filed by the vfz.7 session retrospective (PR #282). Three SFTPGo gotchas each cost a research/debug round and will recur in vfz.3/.4 (user provisioning via the SFTPGo REST API): edition-gating ambiguity, the sftpfs user REST shape, and the default-admin bootstrap env pair. The working reference already exists at `infra/kubernetes/sftpgo-gateway-poc/README.md`; this note makes it discoverable from AGENTS.md.

## Decisions
- **Location:** root `AGENTS.md`, "When Working on Infrastructure" section, as a new `#### SFTPGo operator runbook` subsection after "Server Provisioning with Ansible".
- **Scope:** edition-check guidance + sftpfs REST user shape + default-admin bootstrap + pointer to the PoC README. No code/CI changes.
- **Planning waived:** user requested immediate implementation ("do 7sz immediately").

## References
- Retro source: vfz.7 session (PR #282), filed via session-retrospective
- Working reference: `infra/kubernetes/sftpgo-gateway-poc/README.md`
- SFTPGo edition verify: `internal/vfs/sftpfs.go` in `drakkan/sftpgo` (AGPLv3, no build-tag)
- Provider enum: `sftpgo/sdk` `kms/filesystem.go` (SFTPFilesystemProvider = 5)
- Related tasks: fluxvale-vfz.3 (OIDC/auth), fluxvale-vfz.4 (credential API)

## Validation
- AGENTS.md renders the new subsection cleanly (markdown structure intact).
- The note states provider=5, the BaseSecret password shape, and the USERNAME+PASSWORD env pair.
- `infra-ci` lint unaffected (AGENTS.md is docs; no infra-manifest change).

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-16
- **Closed at:** 2026-07-16
- **Merged via:** PR #287
- **Outcome:** Added an "SFTPGo operator runbook" subsection to root AGENTS.md (Infra section) covering edition-gating verification, the sftpfs REST user shape (provider=5, BaseSecret password), and default-admin bootstrap env pair.
