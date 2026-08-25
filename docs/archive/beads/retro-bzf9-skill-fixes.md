# retro-bzf9 skill/AGENTS.md fixes

**Bundles:** fluxvale-k33, fluxvale-l00, fluxvale-ngo (filed from the bzf.9 session retro)

## Goal

Apply the 3 durable fixes spawned by the bzf.9 session retrospective in a single PR (per engineer direction). All three are doc-only changes (no application code, no tests).

## Context

The bzf.9 session (PRs #309 + #310) hit three recurring friction points that the retro filed as beads issues. Rather than ship three tiny PRs, the engineer asked for one combined PR. Each fix is small enough that the per-issue Validation criteria in beads IS the plan.

## Decisions

- **One PR for all three** (per engineer direction). They're independent, but each is a 1-3 line doc edit — splitting would add ceremony without value.
- **No application code changes**, so the quality gate is `format:check` only (no tests, no build). Per quality-gate skill's "Documentation / skill files only" branch.
- **Branch prefix:** `docs/` (not `pm/`) — these are reviewed/merged via PR like code, not internal task tracking.
- **Beads handling:** close all three issues (k33, l00, ngo) when this PR merges. No parent epic; k33 (the P2) is the primary tracking issue.

## Scope

Three targeted edits:

1. **`apps/web/AGENTS.md`** (fix l00): add a bullet to the Component Library section documenting the `react-refresh/only-export-components` convention. Evidence: PR #309's `PublicLayout.tsx:14` lint warning.

2. **`.agents/skills/pr-approval/SKILL.md` Step 7** (fix k33): replace the `git checkout main` block with worktree-aware instructions, cross-referencing `worktree-workflow` Step 4 which already has the correct pattern. Evidence: post-PR-#309 worktree rebase conflict.

3. **`.agents/skills/quality-gate/SKILL.md` Step 3** (fix ngo): add a "Re-run after edits" note after the Web Quality Gates sequence. Evidence: PR #309's first CI failure on `format:check` after editing test files to fix test failures.

## Validation

- `prettier --check` clean on all 3 edited files (they're in scope of the web prettier config)
- Manual proofread of each edit
- All 3 filed issues' Validation criteria are met by the corresponding edit:
  - l00: an agent reading the AGENTS.md note would extract non-component exports to a sibling file from the start
  - k33: an agent following updated Step 7 in a worktree would `cd` to main repo first, avoiding the rebase conflict
  - ngo: an agent reading the new note would re-run `format:check` after fixing test failures, avoiding the CI failure
- CI: docs-only changes — web-ci runs prettier on `.md` files in apps/web scope, infra-ci and platform-ci skip

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-07-21
- **Closes:** fluxvale-k33, fluxvale-l00, fluxvale-ngo
- **PR:** _(to be filled in when created)_
- **Merged via:** _—_
- **Outcome:** _—_
