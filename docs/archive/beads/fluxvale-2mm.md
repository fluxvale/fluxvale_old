# beads Task: 2mm — Workflow improvements from session retrospective

## Goal

Apply four workflow improvements identified during the `fluxvale-ma6.1` session retrospective: an ESLint rule enforcing the `Icon.tsx` deprecation, a lint-warning cap, documented epic-doc conventions, and a `create-epic` skill.

## Context

After shipping `fluxvale-ma6.1` (Button `asChild` + `PageHeader`), we reviewed the session for process friction. Four concrete gaps surfaced: (1) the `Icon.tsx` deprecation was convention-only with no enforcement; (2) 30 pre-existing lint warnings created noise on every gate run, hiding new regressions; (3) the epic-doc layout convention was undocumented (and the root `AGENTS.md` even showed a misleading literal `fluxvale-epic` directory), which caused a missed per-child-docs step during `ma6` creation; (4) epic creation was improvised rather than codified.

## Decisions

- **`no-restricted-imports` as an error** (not warning) on `@/components/ui/Icon`, with inline `eslint-disable` markers on the 9 existing consumers. Error semantics chosen so new usages are a hard gate; the disables are self-removing as `ma6.3`–`.8` migrate each file. Verified that `paths` (vs `patterns`) is correct for a single exact module, and that errors bypass the `--max-warnings` cap correctly.
- **`--max-warnings 30`** set to the exact current baseline. Caps growth; should be lowered as warnings are fixed. Applied to the `lint` script itself (not just CI) so developers hit it locally.
- **AGENTS.md** corrected to the real layout (`docs/beads/fluxvale-<epic>.md` + `docs/beads/fluxvale-<epic>/fluxvale-<epic>.<N>.md`) with the "create all N+1 docs upfront" rule.
- **`create-epic` skill** modeled on `task-planning`; foregrounds the per-child-docs step and includes dependency-wiring patterns, supersession, an anti-patterns list, and `ma6` as the reference example.

## References

- Retrospective trigger: `fluxvale-ma6.1` (PR #158)
- Files: `apps/web/eslint.config.js`, `apps/web/package.json`, root `AGENTS.md`, `.agents/skills/create-epic/SKILL.md` + 9 `eslint-disable` markers
- Convention reference: `fluxvale-bz4`, `fluxvale-m71` (epic + child-doc layout)

## Validation

- typecheck ✅ · lint ✅ (0 errors, 30 warnings = at the cap) · format ✅ · build ✅ · 236 tests pass · coverage 93.18% (unchanged)
- Empirically verified the lint rule blocks new imports and the cap triggers at warning #31
- `create-epic` skill commands verified against `bd` CLI (incl. `bd children`, `bd dep add --type supersedes`)
- CI: all Web CI jobs + CI Complete pass

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-18
- **Closed at:** 2026-06-18
- **Merged via:** PR #159
- **Outcome:** Shipped 4 workflow improvements — enforceable `Icon.tsx` deprecation (ESLint error + 9 bridge disables), `--max-warnings 30` cap, documented epic-doc convention in AGENTS.md, and a new `create-epic` skill.
