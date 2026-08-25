# fluxvale-i5f — Quality-gate SKILL.md under-documents the platform patch check

## Goal
Sync `.agents/skills/quality-gate/SKILL.md` §4c+ so it documents that the local patch-coverage check covers **both web and platform**, and instructs the agent to refresh **both** coverage reports before running the script.

## Context
Retro-spawned from bzf.1 (PR #269). Original premise ("local patch check is web-only") was investigated and found **false**: the Rust script already checks platform (`platform_uncovered_lines()` + the platform block in `check_patch_coverage()`, added in PR #253). Empirically verified — an added uncovered platform line is correctly flagged and BLOCKs. The real gap was a stale skill doc that described the check as web-only and only told agents to refresh web coverage, which is what led bzf.1's agent to under-trust the local platform verdict.

## Decisions
- **No script change** — it already works. Fix-layer is the skill doc only.
- Rewrite §4c+ to describe the dual web+platform check, the stale-report guard, and the "refresh both reports before running" instruction (web + platform coveralls).

## Validation
- Doc accurately reflects script behavior (platform patch check exists; stale-report guard blocks on a stale `excoveralls.json`).
- Empirical proof already recorded in the beads issue (synthetic uncovered platform line → BLOCK).

## Completion
- **Status:** In Progress
- **Claimed at:** 2026-07-09
