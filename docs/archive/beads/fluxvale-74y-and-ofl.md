# beads Task: 74y + ofl — retro-06h follow-ups (bundled PR)

## Goal

Ship the two recurring friction fixes from the fluxvale-06h session retro as a
single doc/skill-only PR: document the `bd` sync commands, and add an escape
hatch to the quality-gate skill for total-coverage false-BLOCKED from async
non-determinism.

## Context

Filed by the session-retrospective on PR #327. Both are non-code (AGENTS.md +
a skill file), independent, and small — bundled per engineer request. They
share a theme (the 06h session's process friction) but touch different layers.

## Decisions

- **Bundled PR** (engineer's call): one PR for both, `docs/`-prefixed branch.
  These are separable but tiny; the retro explicitly warned against bundling
  *unrelated* gaps — these are same-retro, same-session, non-code, so the
  bundle is pragmatic and reviewable as one unit.
- **74y (AGENTS.md):** add `bd dolt commit` + `bd dolt push` rows to the Beads
  Quick Reference. `bd sync` is not a command; the real sync is
  `bd dolt commit && bd dolt push` (refs/dolt/data on the git remote).
- **ofl (quality-gate skill):** add a "4c-false-positive" escape hatch to Step
  4c. The patch check (added-line coverage) is authoritative — CI's
  `codecov/patch` enforces it; the total is informational. Override a BLOCKED
  total-delta verdict **only if** (1) patch coverage clean, (2) no test files
  deleted / no assertions removed (the sole silent-loss path for unchanged
  source), and (3) best-of-3 **median** ≥ baseline. Tightened after automated
  review flagged that the original "1-of-3 + per-file-diff" could admit real
  regressions via deleted tests or a lucky sample.
- ⚠️ No live server execution; no compiled code → quality-gate "Documentation /
  skill files only" path (Step 5 + 6).

## References

- `AGENTS.md` — "Beads Issue Tracker > Quick Reference"
- `.agents/skills/quality-gate/SKILL.md` — Step 4c (Compare and Enforce)
- Retro evidence: PR #327 session (branch 96.4–96.9 / main 96.8–97.0; the
  `-0.28%` false BLOCKED; `bd sync` error on the ozu epic close)

## Validation

- `diff` review only — no build/test/dialyzer/coverage applies (no compiled
  code changed). CI's paths-filter should not trigger platform/web jobs.
- 74y: a closing session would run the documented `bd dolt commit && bd dolt
  push` directly instead of guessing `bd sync`.
- ofl: a future PR hitting the same false-BLOCKED would resolve via the
  documented three-condition hatch instead of ad-hoc re-runs.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Merged via:** PR #331
- **Issues:** fluxvale-74y, fluxvale-ofl
- **Outcome:** Documented `bd dolt commit && bd dolt push` sync in AGENTS.md; added a strict three-condition escape hatch to the quality-gate skill for async-coverage-noise false-BLOCKED verdicts.
