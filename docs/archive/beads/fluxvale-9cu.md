# fluxvale-9cu: Add PR Approval Skill for Engineer Workflow

## Goal

Create a new agent skill that automates the end-to-end PR approval and merge flow, so engineers can simply say "approve" and the agent handles all the cleanup.

## Context

Previously, when an engineer approved a PR, the agent had no standardized workflow for:
- Closing the associated beads task
- Updating metadata and documentation
- Merging the PR
- Cleaning up branches

This led to inconsistencies and manual follow-up steps.

## Decisions

1. **Skill-based approach**: Added to `.agents/skills/pr-approval/SKILL.md` so it's version-controlled and shared across all engineers.
2. **Squash merge by default**: Most PRs are single-purpose; squash keeps history clean.
3. **No passive metadata export**: `.beads/issues.jsonl` and `.beads/interactions.jsonl` are gitignored to prevent merge conflicts; the Dolt database is the sole source of truth and syncs via `refs/dolt/data`.
4. **Edge cases handled**: Already-merged PRs, branch protection blocks, missing beads issues, missing task docs.

## Reference

- PR: #28
- Skill file: `.agents/skills/pr-approval/SKILL.md`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-17
- **Merged via:** PR #28
- **Outcome:** Added the `pr-approval` agent skill with 7-step workflow and comprehensive edge case handling.
