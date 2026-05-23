# beads Task: bht — Bump app versions to 0.1.0 for initial release

## Goal
Bump both `apps/platform` and `apps/web` version numbers from `0.0.0` to `0.1.0` and prepare changelogs for the initial release.

## Context
We have completed all foundational work for both the Phoenix API and React SPA. The next step is to cut the first release. We follow a specific release process: version bump PR first, then git tags after merge.

## Decisions

- **Bump both apps to 0.1.0 in a single PR** — The version change is mechanical and related to the same milestone.
- **Move [Unreleased] entries to [0.1.0] section in both changelogs** — This captures all initial work under the first release.
- **Create tags only after PR is merged** — Follows the established release process.

## Validation

- [x] `apps/platform/mix.exs` version reads `0.1.0`
- [x] `apps/web/package.json` version reads `0.1.0`
- [x] Both CHANGELOGs have `[0.1.0]` section with all initial features
- [x] CI passes on the PR

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-23
- **Closed at:** 
- **Merged via:** PR #
- **Outcome:** 
