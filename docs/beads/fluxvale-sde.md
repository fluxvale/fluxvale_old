# beads Task: sde — AGENTS.md: mark Completion block as Closed at PR creation

## Goal
Reinforce in AGENTS.md that the beads Completion block must be marked Closed (not In Progress) at PR creation time.

## Context
Retro finding from ozu.1 session (PR #275). quality-gate Step 8c already says this, but AGENTS.md's "Record PR state durably" doesn't — and AGENTS.md is always visible even when the skill isn't loaded.

## Decisions
- Fix-layer: AGENTS.md (root)
- Update the "Record PR state durably" bullet to explicitly say Closed

## Validation
AGENTS.md bullet matches quality-gate Step 8c guidance.

## Completion

- **Status:** Closed
- **Closed at:** 2026-07-10
- **Merged via:** PR #278 — https://github.com/fluxvale/fluxvale/pull/278
- **Outcome:** Updated AGENTS.md "Record PR state durably" to explicitly instruct marking Completion block as Closed at PR creation time.
