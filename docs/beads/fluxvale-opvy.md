# fluxvale-opvy — platform AGENTS.md: Ash + coverage gotchas from vfz.11

**Type:** task · **Priority:** P3 · **Spans:** also `fluxvale-key4` (same PR)

## Goal
Add the four recurring Ash/coverage gotchas hit during PR #332 (vfz.11) to `apps/platform/AGENTS.md` so the next session avoids the same debug cycles.

## Context
Filed by the `session-retrospective` after vfz.11 merged. All four cost real debug iterations; all will recur for any agent doing Ash resource / deploy-path work.

## Decisions
- **Placement:** all in `apps/platform/AGENTS.md`.
  - Ash `get?` NotFound wrapping + struct-patterns-in-resource-modules + `for_create` module-arg → new subsections under `## Ash Resource Module Quirks` (broaden its "Three friction points" intro).
  - coveralls-ignore multi-line clause body → enhance the existing note at the `### Coverage Patterns` line 146 paragraph.
- **One PR with `fluxvale-key4`** (both are trivial doc fixes from the same retro).

## Validation
- `mix format --check-formatted` clean (AGENTS.md is markdown; no compile/test impact).
- An agent reading the updated sections would not repeat the 4 cycles.

## Completion
- **Status:** In Progress
- **Claimed at:** 2026-08-07
- **Closed at:** —
- **Merged via:** —
