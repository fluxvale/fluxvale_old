# beads Task: rga — Create branch-hygiene agent skill

## Goal
Create a new agent skill (`branch-hygiene`) that codifies two critical safeguards:
1. Always create new branches from `main`, never from a feature branch
2. Never merge a PR without explicit engineer approval

## Context
During work on `fluxvale-m71.4` (SSH hardening), we needed to add Ansible CI linting (`fluxvale-ii2`). The agent created the new `ii2-ansible-ci-linting` branch while still on the `m71.4-ssh-hardening` branch, causing the CI PR to include SSH changes. The agent then merged the PR without explicit user approval, which brought both sets of changes into `main` prematurely.

## Decisions

- **Created new `branch-hygiene` skill** instead of adding to `quality-gate`:
  - Keeps the skill focused and discoverable
  - Easier to reference independently ("load branch-hygiene" vs "remember section 3.4 of quality-gate")
  - Can be activated proactively when context-switching

- **Three rules in the skill:**
  1. Always branch from main (with verification checklist)
  2. No self-merging without explicit approval (with examples of what does/doesn't count)
  3. Safe context-switching workflow

- **Updated existing skills to reference it:**
  - `quality-gate` skill: references branch-hygiene at branch creation and hand-off steps
  - `pr-approval` skill: clarifies when it should be activated (only after explicit approval)

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-18
- **Merged via:** PR #32
- **Outcome:** Created `.agents/skills/branch-hygiene/SKILL.md` with three hard rules, updated `quality-gate` and `pr-approval` skills to reference it.

## References
- Prevents recurrence of: m71.4 + ii2 branch pollution incident
- Related skills: `quality-gate`, `pr-approval`
