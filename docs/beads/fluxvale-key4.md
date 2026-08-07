# fluxvale-key4 — quality-gate skill: clarify coverage script runs from worktree root

**Type:** task · **Priority:** P3 · **Spans:** also `fluxvale-opvy` (same PR)

## Goal
Clarify in the `quality-gate` skill (Step 4) that the coverage Rust script must run from the **worktree** root (where `cover/excoveralls.json` lives), not the main repo root.

## Context
Filed by the `session-retrospective` after vfz.11. Running the script from the main repo root produced silent no-output (stale/absent reports); the worktree root is correct. The skill says "workspace root" — ambiguous in a worktree.

## Decisions
- Edit `.agents/skills/quality-gate/SKILL.md` Step 4a: add a one-sentence clarification + example using the worktree path.

## Validation
- Next worktree session runs the script once from the worktree root and gets the report immediately.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-08-07
- **Closed at:** 2026-08-07
- **Merged via:** PR #334
- **Outcome:** Clarified quality-gate skill Step 4a that the coverage script runs from the worktree root, not the main repo.
