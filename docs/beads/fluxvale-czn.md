# beads Task: czn — Quality-gate: add platform patch-coverage check

## Goal
Extend the quality-gate Rust script to check platform (Elixir) patch coverage, not just web, so uncovered platform added lines are caught locally before pushing.

## Context
The local quality-gate script only intersected web coverage with added lines. Platform-only PRs with uncovered added lines passed the local gate and failed CI's codecov/patch.

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-07
- **Merged via:** PR #253
- **Outcome:** Added `platform_uncovered_lines()` reading excoveralls.json; `check_patch_coverage()` now checks both web and platform, reporting misses from either.
