# beads Task: ara — Add patch-coverage check to quality-gate skill

## Goal
Catch uncovered added lines locally (before push) instead of via a failed CI `codecov/patch`.

## Decisions
- Extended the quality-gate Rust script: parse istanbul statement/branch maps → uncovered lines; parse `git diff origin/main` → added lines; intersect (web only); print a Patch section; block the verdict on any uncovered added line. Skips gracefully (no diff / no web coverage).
- Used `--src-prefix= --dst-prefix=` so diff paths are bare (repo sets `diff.mnemonicprefix` → `w/…` prefixes that broke matching).
- Documented as Step 4c+ in the skill.

## Validation
- cargo fmt/build/clippy clean (5 pre-existing clippy warnings untouched). End-to-end: synthetic uncovered added line flagged + blocked; reverted → clean.

## Completion
- **Status:** Closed
- **Closed at:** 2026-06-19
- **Merged via:** PR #176
- **Branch:** `ara-quality-gate-patch-coverage`
