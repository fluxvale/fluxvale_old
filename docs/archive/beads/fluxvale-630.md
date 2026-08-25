# beads Task: 630 — AGENTS.md: test-DB hazards

## Goal
Document the `mix run -e` sandbox-bypass hazard and the cross-worktree schema-conflict hazard so agents don't pollute the shared test DB or lose time to spurious failures.

## Context
Probe scripts using `mix run -e` against `MIX_ENV=test` wrote directly to the shared container, bypassing the sandbox. Separately, divergent worktree migrations left the shared DB schema incompatible.

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-07
- **Merged via:** PR #253
- **Outcome:** Root AGENTS.md "Local test database" section expanded with the `mix run -e` anti-pattern and the cross-worktree reset procedure.
