# fluxvale-in8 + fluxvale-vcb — Fix vfz.8 doc gaps (bundled retro follow-up)

**Type:** bundled documentation fix · **Priority:** P2 · **Closes:** `fluxvale-in8`, `fluxvale-vcb`

## Goal

Fix the knowledge gaps surfaced by the vfz.8 session retro: (in8) correct the aspirational `sftpgo gen host_keys` references that led to a CrashLoopBackOff initContainer, and (vcb) document four live-infra patterns in AGENTS.md that cost real time during the live apply.

## Context

Both issues were filed from the vfz.8 session retro (PR #304, merged 2026-07-20). They are bundled into one PR because they share an origin, are pure documentation changes, and touch overlapping files (AGENTS.md + operator runbook). Total diff is small (~3 files, no code, no tests).

## Decisions

### Bundling rationale
- Both are doc-only changes from the same retro
- Total: AGENTS.md + `docs/infra/sftpgo-operator.md` + vfz.7 task doc note = 3 files
- Under the task-planning ~6-file / ~300-line threshold
- Anti-bundling guidance targets code changes with separable review complexity; pure doc fixes don't have that risk

### Scope — fluxvale-in8 (sftpgo gen host_keys)
Fix the wrong command reference in three places:
1. **`docs/infra/sftpgo-operator.md` §4 (L123):** replace `sftpgo gen hostkeys` with the native auto-generation approach (set `sftpd.host_keys` paths with `id_*` basenames on a PVC; SFTPGo's `checkHostKeyAutoGeneration` creates each key on first boot). Also update the §4 intro paragraph which currently says the PoC is the source of truth — the PoC also had the wrong recipe.
2. **`infra/kubernetes/sftpgo-gateway-poc/README.md` (L92-95):** same correction.
3. **`docs/beads/fluxvale-vfz/fluxvale-vfz.7.md` (L102):** add a correction note — the doc says "tracked in fluxvale-vfz.8" and vfz.8 shipped the correct approach; link to what vfz.8 actually did.

Plus an AGENTS.md note: "Before building an initContainer around a CLI subcommand, verify the command exists in upstream source." (This overlaps with vcb's AGENTS.md additions — combine into one subsection.)

### Scope — fluxvale-vcb (live-infra patterns)
Add an "Infra live-apply patterns" subsection to root AGENTS.md covering:
1. **fnox two-file requirement:** adding a platform Secret requires editing BOTH `fnox/defaults/main.yml` AND `infra/secrets/fnox.toml`
2. **Cloudflare proxy limitation:** `*.fluxvale.app` is proxied (orange cloud, HTTP-only); non-HTTP services need a grey-cloud A record
3. **Ansible `--forks 1` for nuremberg-01:** default forks trips sshd's `srclimit_penalise` + UFW `limit`
4. **SSH port-change sequence:** the ssh role's `restart sshd` handler hangs on port changes; document the workaround

## References

- Source retro: vfz.8 session (PR #304, merged 2026-07-20)
- SFTPGo source confirming `gen` has no subcommands: `drakkan/sftpgo` `internal/cmd/gen.go`
- SFTPGo source confirming auto-generation: `internal/sftpd/server.go:923` (`checkHostKeyAutoGeneration`)
- Related: `fluxvale-vfz.7` (gateway, PR #282), `fluxvale-vfz.8` (staging apply, PR #304)

## Validation

- `grep -rn "sftpgo gen" .` returns zero matches that recommend the command (correction notes saying "does not exist" are fine)
- Operator runbook §4 matches what `infra/flux/base/sftpgo-gateway/deployment.yaml` actually does (env vars + native auto-gen, no initContainer)
- AGENTS.md "Infra live-apply patterns" subsection reads clearly to someone who hasn't seen the vfz.8 session
- No CI checks should fail (doc-only; the paths-filter will skip platform/web jobs)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #308
- **Outcome:** Corrected `sftpgo gen host_keys` references in operator runbook + PoC README + vfz.7 task doc (pointed at native `checkHostKeyAutoGeneration`). Added "Infra live-apply patterns" subsection to AGENTS.md covering fnox two-file requirement, Cloudflare non-HTTP limitation, Ansible `--forks 1` for nuremberg-01, SSH port-change handler workaround, and CLI-subcommand verification. Closes both fluxvale-in8 and fluxvale-vcb.
