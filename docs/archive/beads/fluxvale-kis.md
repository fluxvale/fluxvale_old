# beads Task: kis — Document AshJsonApi error serialization + create-policy ownership patterns

## Goal

Add two pitfall notes to `apps/platform/AGENTS.md` so future agents don't repeat the i2q.5 session's mistakes.

## Context

Session retro (fluxvale-i2q.5, PR #258) surfaced two recurring AshJsonApi knowledge gaps that cost significant debugging time.

## Decisions

- **Doc-only task** — no code changes, no tests needed
- Two notes added to `apps/platform/AGENTS.md` under the existing "Ash JSON:API Pitfalls" section:
  1. Error serialization: `add_error` with bare strings/Error structs → 500 or crash; use `field: :attr, message: "..."` for 400
  2. Create policy ownership: `actor_present()` doesn't validate parent resource ownership; add an explicit validation

## Validation

- `mix compile --warnings-as-errors` passes (no code changes, but verify AGENTS.md doesn't break anything)
- CI green (doc-only PR)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-08
- **Closed at:** 2026-07-08
- **Merged via:** PR #261
- **Outcome:** Added two CRITICAL checklist items to review-ash-framework skill: error serialization pattern and create-policy ownership validation.
