# beads Task: 64o.6 — OpenAPI diff PR comment

## Goal

On PRs that change the platform API, automatically post a comment showing endpoint and schema deltas (breaking + additive) using `oasdiff`, so the reviewer can see the API contract impact at a glance without diffing controllers by hand.

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Near-zero maintenance — pure automation on top of the already-generated OpenAPI spec. The platform already emits OpenAPI (consumed by `apps/web` `npm run generate-types`); this just diffs it between the PR head and base.

## Decisions

- **Tool:** `oasdiff` (github/Tufin/oasdiff) — purpose-built for OpenAPI breaking-change detection. Alternative: redocly; oasdiff is leaner for this use case.
- **Trigger:** PRs touching `apps/platform/**` (gated via paths-filter, matching existing platform change detection).
- **Comment format:** Two sections — "Breaking changes" (must-fix) and "Additive changes" (informational). Posted via `actions/github-script` or `marocchino/sticky-pull-request-comment`.
- **Baseline:** Diff PR head OpenAPI against base-sha OpenAPI (generate both in the job). No persistent baseline store needed.

## Scope Boundaries

- **In:** CI job that generates base+head OpenAPI, runs oasdiff, posts a PR comment.
- **Out:** Enforcing no-breaking-changes as a gate (informational comment only, initially). API smoke execution (`64o.5` covers that).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation)
- OpenAPI: platform-generated spec (see AGENTS.md type-gen workflow)
- Change detection: `.github/workflows/ci.yml` (dorny/paths-filter)
- oasdiff: https://github.com/Tufin/oasdiff

## Validation

- A PR that adds/changes a platform endpoint gets an auto-comment with the delta.
- A PR with no API changes gets no comment (or an explicit "no API changes" comment).
- Breaking changes are correctly flagged.

## Completion

- **Status:** Planning
- **Claimed at:** —
