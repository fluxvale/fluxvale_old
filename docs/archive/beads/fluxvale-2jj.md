# beads Task: 2jj — Quality-gate refuses to trust a stale coveralls report

## Goal
Make the local quality gate self-protecting against a stale `apps/platform/cover/excoveralls.json`, so a coverage report that predates the latest source edit can never produce a false "Patch: clean → READY TO COMMIT".

## Context
Filed by the ge3.2 session retrospective (PR #259). There, I ran `mix format && MIX_ENV=test mix coveralls.json` from the **repo root**; `mix format` errored at the root (no root `.formatter.exs`), short-circuiting the `&&` so `coveralls` never ran. The Rust quality-gate script then read a **stale** report and printed "Patch: no uncovered added lines → READY TO COMMIT". I pushed, and CI's `codecov/patch` **failed** on a defensive branch the stale report didn't reflect — costing a fix-commit + second CI run.

## Decisions
- **Freshness check in the Rust script (the durable guard).** `check_patch_coverage` now consults `platform_report_stale()`, which stats `excoveralls.json` vs the newest `.ex`/`.exs` under `apps/platform/{lib,test}`. If the diff touches platform source and the report is older, the gate returns a new `PatchCoverage::Stale` variant → verdict BLOCKED (`⚠️ stale coverage report`). This makes the local gate self-protecting regardless of human discipline.
- **Only enforced when there's a platform diff** — a docs/web-only PR doesn't have its verdict blocked by an unrelated stale platform report.
- **AGENTS.md + quality-gate SKILL.md notes (the human-facing guard).** Document that `mix` commands run from `apps/platform` (no root `mix.exs`/`.formatter.exs`), that the Rust script runs from the **repo root** (root-relative report paths), and that a `&&`-chain short-circuits on a failing command.

## Validation
- Constructed a stale-report scenario (stale `excoveralls.json` + an uncommitted platform edit): gate printed `⚠️ Patch: stale coverage report` and verdict BLOCKED.
- Freshened the report mtime: stale warning disappeared, gate fell through to normal patch checking.
- `cargo build` clean (no warnings).
- Replay test: had this guard existed during ge3.2, the stale report (older than the refactored `accounts.ex`) would have blocked instead of printing a false "patch clean", preventing the CI `codecov/patch` failure.

## References
- Originating session: PR #259 (fluxvale-ge3.2)
- Code: `.agents/skills/quality-gate/scripts/quality-gate/src/main.rs` (`platform_report_stale`, `PatchCoverage::Stale`)
- Docs: `AGENTS.md` "Platform coverage invocation"; `.agents/skills/quality-gate/SKILL.md` Step 3 + Step 4a

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-09
- **Merged via:** PR #262
- **Outcome:** The Rust quality-gate script now refuses to trust a stale `excoveralls.json` (mtime vs newest source under `apps/platform/{lib,test}`); a stale report prints `⚠️ stale coverage report` and blocks the verdict. AGENTS.md + quality-gate SKILL.md document the apps/platform-vs-workspace-root CWD rules.
