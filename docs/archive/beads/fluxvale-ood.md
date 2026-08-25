# fluxvale-ood: Update Skills for pm/ Branch Naming and Optional Beads Tracking

## Goal

Update both the quality-gate and pr-approval agent skills to support new branch naming conventions and make beads tracking optional for pure project management work.

## Context

We identified that requiring a beads issue for every PM action (like restructuring epics or closing superseded issues) created unnecessary overhead. We also wanted to allow conventional commit prefixes (feat/, fix/, chore/, etc.) alongside the existing <id>-description format.

## Decisions

1. **PM-only branches** (`pm/<description>`): No beads issue required, no task doc required, only branch safety and normal PR flow
2. **Code branches**: Can use `<id>-description` or conventional prefixes (`feat/`, `fix/`, `chore/`, `docs/`, `refactor/`, `test/`, `infra/`)
3. **pr-approval skill**: Updated to skip beads closing and doc updates for `pm/` branches
4. **quality-gate skill**: Updated decision tree and Go/No-Go rules with PM exemptions

## Reference

- PR: #29
- Updated files:
  - `.agents/skills/quality-gate/SKILL.md`
  - `.agents/skills/pr-approval/SKILL.md`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-17
- **Merged via:** PR #29
- **Outcome:** Both skills now support `pm/` branches without beads tracking, and code branches can use conventional commit prefixes.
