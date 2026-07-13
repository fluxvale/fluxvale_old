# beads Task: 3gn — quality-gate: extend coverage-report staleness guard to web

## Goal

Mirror the existing platform coverage staleness check for the web report: if `apps/web/coverage/coverage-final.json` predates the newest `.ts`/`.tsx` under `apps/web/src`, block the patch verdict with a remediation message.

## Context

The Rust quality-gate script (`quality-gate/src/main.rs`) already has a staleness guard for the platform report (`platform_report_stale`, line 221) — it refuses to trust `excoveralls.json` if it predates the newest `.ex`/`.exs` under `apps/platform/{lib,test}`. There is **no equivalent for the web** `coverage-final.json`. A stale web report (e.g. a `test:coverage` run that didn't overwrite the file, or source edited after the run) silently produces a misleading patch verdict — as observed in the i2q.6 / PR #268 session where 12 phantom uncovered lines appeared instead of the real 9.

## Decisions

- **Generalize `newest_source_mtime`** to accept an `extensions: &[&str]` parameter instead of hardcoding `.ex`/`.exs`. Both platform and web callers pass their own extension list. This avoids duplicating the recursive walk.
- **Scan `apps/web/src` only** (not `apps/web/` root). Vitest test files are co-located with source under `src/`, so this captures both. Config files (`vite.config.ts`, `vitest.config.ts`) at the app root are not source the patch check consults.
- **Gate on `has_web_diff`** — only block when the diff actually contains `apps/web/src/` files, mirroring the platform pattern (`has_platform_diff`). A platform-only diff with a stale web report should not block.
- **Reuse the existing `PatchCoverage::Stale` variant** — no new enum variant needed; the output path (line 508) already prints `⚠️ stale coverage report` and blocks.

## References

- Beads issue: fluxvale-3gn
- Originating session: i2q.6 / PR #268
- Existing platform guard: `platform_report_stale()` at `main.rs:221`, called at `main.rs:371`
- Web coverage loader: `web_uncovered_lines()` at `main.rs:145`, report path `apps/web/coverage/coverage-final.json`

## Validation

- `cargo build` from `.agents/skills/quality-gate/scripts/quality-gate/` — compiles clean
- **Stale web report + web diff → BLOCKED**: edited `apps/web/src/lib/utils.ts` after coverage run, gate printed `⚠️ stale coverage report` + BLOCKED
- **Fresh web report + web diff → READY**: re-ran `npm run test:coverage`, gate printed `✅ Patch: no uncovered added lines` + READY
- **Stale web report + no web diff (platform/docs only) → READY**: touched web source file but no web diff in git, gate correctly did NOT block

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-13
- **Closed at:** 2026-07-13
- **Merged via:** PR #281
- **Outcome:** The Rust quality-gate script now refuses to trust a stale `coverage-final.json` (mtime vs newest `.ts`/`.tsx` under `apps/web/src`); a stale report prints `⚠️ stale coverage report` and blocks the verdict. AGENTS.md + quality-gate SKILL.md updated.
