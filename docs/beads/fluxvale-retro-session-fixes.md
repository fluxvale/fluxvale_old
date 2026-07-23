# Retro session fixes — `maz` / `92t` / `88c` / `rhq`

**Type:** doc/skill batch · **Priority:** P2/P3 · **Single PR**

## Goal

Ship the four durable fixes from the 2026-07-22 session retro (post-`ozu.6` +
`bbt`/`kyd`/`2te` merges). Each captures a concrete friction point with a
specific evidence trail so the next agent/session doesn't re-hit it.

## Context

The session produced two merged PRs (#305 docs closeout + #316 staging browser
access) and surfaced four recurring process gaps. Each fix below was validated
against the original friction moment — "if this fix had been in place, the
friction would not have occurred."

## Decisions

- **Single PR for all four.** All are doc/skill edits (no application code);
  all share the retro theme; all are small. Splitting would force four review
  cycles for no benefit. The engineer explicitly asked for one PR.
- **Not an epic.** Four issues is below the 5+ epic threshold from
  `session-retrospective`; and these are doc-only fixes spanning one conceptual
  layer (agent guidance), not multi-layer code work.
- **Combined planning doc** (this file) rather than one-per-issue. Each beads
  issue is small (1-3 paragraphs of doc/skill text); the combined doc keeps the
  batch navigable. Each issue's Completion block references this doc + the PR.

## The four fixes

### `fluxvale-maz` — Netcup SSH access post-vfz.8 (AGENTS.md, P2)

**Evidence (2026-07-22):** Tried `ssh root@159.195.151.119` (port 22) per the
`fluxvale-j24.3` task-doc convention; got an SFTPGo banner. Asked the engineer,
who said port moved to 22222 in `vfz.8` (PR #304). Then my early `BatchMode=yes`
attempts failed host-key verification, which fail2ban counted as auth failures
→ IP blocked on 22222 for ~1h.

**Fix-layer:** root AGENTS.md, "When Working on Infrastructure" section.

**Proposed fix:** Add a "Netcup SSH access" subsection covering:
- Port 22222, not 22 (22 is the SFTPGo gateway since vfz.8).
- fail2ban is active on 22222 with `maxretry=3 bantime=3600` — bootstrap the
  host key via `ssh-keyscan -p 22222 159.195.151.119 >> ~/.ssh/known_hosts`
  BEFORE any auth attempt; avoid `BatchMode=yes` until the key is trusted.
- Reference the `ansible-provisioning` skill + `vfz.8` task doc as the source
  of truth if the port moves again.

**Validation:** If the note had existed, the agent would have SSH'd on 22222
first try, bootstrapped the host key, and avoided the fail2ban trip.

### `fluxvale-92t` — `git pull --rebase` upstream gotcha (worktree-workflow skill, P2)

**Evidence (2026-07-22):** After committing the ozu.6 E2E results doc, `git
push` was rejected ("tip of branch behind remote counterpart"). Ran `git pull
--rebase` — which pulled the branch's OWN remote (`origin/ozu.6-closeout-e2e-cleanup`),
not main, because `git push -u origin HEAD:<branch>` (the documented first-push
pattern) sets upstream to the branch's own remote. The branch stayed based on
stale main; PR #305 then showed main's commits #303/#304/#306/#307 as part of
the diff. Recovered via `git reset --hard origin/main && git cherry-pick` +
force-push.

**Fix-layer:** `.agents/skills/worktree-workflow/SKILL.md` Step 4.

**Proposed fix:** Extend the existing "First-push gotcha" callout with a
**"Syncing with latest main"** subsection: after the first push, bare `git
pull --rebase` syncs with the branch's own remote (not main); to rebase onto
latest main, use `git pull --rebase origin main` explicitly, or `git fetch
origin && git rebase origin/main`. Warn that getting this wrong silently
leaves the branch based on stale main and contaminates the PR diff with main's
unrelated commits.

**Validation:** If the warning had existed, the agent would have run `git pull
--rebase origin main` instead of bare `git pull --rebase`, avoiding the
contamination + force-push recovery.

### `fluxvale-88c` — Flux sync coverage map (AGENTS.md, P2)

**Evidence (2026-07-22):** `bbt`'s cert-manager fix at
`infra/kubernetes/cert-manager/certificate-staging.yaml` wasn't picked up by
Flux after merge — because Flux's root `GitRepository` only watches
`infra/flux/**`. Had to discover this by trial (live-applied manually via
`kubectl apply -f`). No AGENTS.md note explains the split.

**Fix-layer:** root AGENTS.md, "When Working on Infrastructure" section.

**Proposed fix:** Add a "Flux sync coverage" subsection listing:
- **Auto-synced** (Flux watches via `infra/flux/kustomization.yaml` →
  `../base/apps` + staging/production overlays): `infra/flux/**`, including
  the base apps, staging overlay, production overlay.
- **NOT auto-synced** (require manual `kubectl apply` or Ansible):
  `infra/kubernetes/**` (cert-manager Certificates/Issuers, namespace
  manifests, the sftpgo-gateway base), `infra/ansible/**` (server-level
  config), `infra/helm/**` (reference values — actual Helm releases are
  Flux-managed via HelmRelease CRs in `infra/flux/base/helm/`).
- Cross-reference: the lint-k8s CI job (`.github/workflows/infra-ci.yml`)
  validates YAML syntax + kustomize build for both Flux-managed and
  non-managed paths, but CI does NOT apply anything — applying is a
  separate post-merge step.

**Validation:** If the map had existed, the agent would have known immediately
that `cert-manager/**` needs manual apply (no trial-and-error).

### `fluxvale-rhq` — live-server-testing: verify access matches current infra (skill, P3)

**Evidence (2026-07-22):** The skill's pre-test checklist says "Key access
verified" but assumes the SSH port/key in the docs is current. The SSH port
had silently moved to 22222 in vfz.8 (merged days earlier); the agent
discovered this only by trying port 22, getting an SFTPGo banner, and asking
the engineer.

**Fix-layer:** `.agents/skills/live-server-testing/SKILL.md`.

**Proposed fix:** Add a "Step 0: Verify access matches current infra state"
before the existing "Pre-Test Checklist": before assuming the documented
access path (port, IP, user, key) is current, check (a) recent task docs in
`docs/beads/fluxvale-vfz/` and similar for port/key relocations, (b) the
"Netcup SSH access" section of root AGENTS.md (added by `maz`), (c) the
Ansible defaults at `infra/ansible/roles/{ssh,ufw,fail2ban}/defaults/main.yml`
which are the source of truth for SSH/UFW config. Don't rely on the skill's
own examples being up to date.

**Validation:** If the step had existed, the agent would have read vfz.8's
task doc before assuming port 22, surfacing the 22222 relocation proactively.

## Scope Boundaries

**In scope:** 4 file edits (root AGENTS.md, two skill SKILL.md files), plus
this combined planning doc. No code changes.

**Out of scope:** updating individual older task docs that reference port 22
(`fluxvale-j24.3`, `fluxvale-i2q.3`, etc.) — the AGENTS.md note is the durable
fix; individual task docs are historical artifacts and shouldn't be rewritten
retroactively.

## References

- Retro source: this session (PRs #305 + #316 merges)
- File targets:
  - `AGENTS.md` (root) — `maz` + `88c` (both in "When Working on Infrastructure")
  - `.agents/skills/worktree-workflow/SKILL.md` Step 4 — `92t`
  - `.agents/skills/live-server-testing/SKILL.md` — `rhq`
- Related closed work that surfaced these: `fluxvale-ozu.6`, `fluxvale-bbt`,
  `fluxvale-kyd`, `fluxvale-2te`, `fluxvale-vfz.8`.

## Validation

- `yamllint`/markdown lint via CI (lint-k8s job runs `yq` on YAML; markdown
  isn't linted by CI but should render cleanly).
- Manual: each section's claim is verifiable against the cited source (e.g.
  `infra/ansible/roles/ssh/defaults/main.yml: ssh_port: 22222` for the `maz`
  note; `infra/flux/kustomization.yaml` resource list for the `88c` map).
- No compile/test impact (docs-only).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-22
- **Merged via:** PR #318 — https://github.com/fluxvale/fluxvale/pull/318
- **Outcome:** Shipped four durable process fixes from the 2026-07-22 session retro: (1) AGENTS.md "Netcup SSH access (post-vfz.8)" subsection documenting port 22222 + fail2ban behavior + host-key bootstrap (`maz`); (2) AGENTS.md "Flux sync coverage" table of which `infra/**` paths Flux auto-syncs vs require manual `kubectl apply` (`88c`); (3) worktree-workflow skill "Syncing-with-main gotcha" warning about `git pull --rebase` defaulting to the branch's own remote after first push (`92t`); (4) live-server-testing skill "Step 0: Verify access matches current infra state" before the Pre-Test Checklist (`rhq`). Closes `maz`, `88c`, `92t`, `rhq`.
