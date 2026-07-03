# beads Task: bs3 — Regenerate types.ts offline + add CI staleness check

## Goal

Regenerate the stale `apps/web/src/api/types.ts` from the AshJsonApi spec **via offline generation** (not the live server), and add a CI staleness check so it can never silently drift again. Unblocks `fluxvale-1pc.3`.

## Context

`fluxvale-or3` (investigation, closed) proved the generator is healthy — `types.ts` was just never regenerated after AshJsonApi was configured (a stale scaffolding artifact). Two enablers already existed:
- `apps/platform/priv/scripts/dump_openapi.exs` — renders the spec **offline** (no server/DB) via `FluxValeWeb.AshJsonApiRouter.spec/0`.
- `.github/workflows/openapi-diff.yml` — already ran that dump in CI for breaking-change detection.

So this is small wiring, not new infrastructure.

## Decisions

- **Offline generation, no server.** `generate-types` now runs `dump_openapi.exs` → `/tmp/fluxvale-openapi.json` → `openapi-typescript`, mirroring the existing `openapi-diff.yml` pattern. Removes the "server must be running" fragility that caused the staleness.
- **Staleness job colocated with OpenAPI diff.** Added a `types-staleness` job to `openapi-diff.yml` (reuses the Elixir + spec-dump setup). It runs under the existing `openapi` change condition (spec-relevant changes), regenerates `types.ts`, and `git diff --exit-code`s against the committed file. No `ci.yml` change needed — the reusable workflow is already wired into `ci-complete`, so a staleness failure fails CI.
- **Generated file stays unformatted.** `src/api/types.ts` is already in `.prettierignore` + eslint `globalIgnores`, so the committed raw `openapi-typescript` output matches what the staleness job regenerates (verified deterministic). No formatter step in generation.
- **New contract:** any backend PR that changes a public Ash attribute must regenerate `types.ts` in the same PR (the staleness gate enforces it). Documented in root + web `AGENTS.md`.
- **Out of scope:** migrating frontend consumers off the hand-maintained bridge types (`catalog-types.ts`, `pod-types.ts`) — separate larger issue.

## Scope

**Done:**
- `apps/web/package.json` — `generate-types` switched to offline spec dump.
- `apps/web/src/api/types.ts` — regenerated (53 → 2509 lines; now includes `paths`, `operations`, and `configurable_env_vars` across resources).
- `.github/workflows/openapi-diff.yml` — new `types-staleness` job.
- `AGENTS.md` + `apps/web/AGENTS.md` — corrected the "backend must be running" guidance; documented offline generation + the staleness contract.

## Validation

- `npm run generate-types` runs offline (no server) and produces a complete `types.ts`.
- Regeneration is **deterministic** (re-running yields zero diff → staleness check is sound).
- `npm run ci` gates green: format ✅, lint ✅ (29 warnings < 30), typecheck ✅, test:coverage ✅ (461 tests, 95.46%), build ✅.
- Quality gate: Web 95.28% (baseline 89.55%, +5.73%), patch clean.

## References

- Investigation: `fluxvale-or3` (findings in `docs/beads/fluxvale-or3.md`)
- `apps/platform/priv/scripts/dump_openapi.exs` (offline spec dump)
- `.github/workflows/openapi-diff.yml` (existing CI pattern; now hosts staleness job)
- Unblocks: `fluxvale-1pc.3`

## Completion

- **Status:** Implemented
- **Claimed at:** 2026-07-03

### Outcome
- `generate-types` switched to offline spec dump (no server/DB).
- `types.ts` regenerated 53 → 2509 lines (now includes `configurable_env_vars`).
- `types-staleness` job added to `openapi-diff.yml` (runs under the `openapi` condition; fails CI via `ci-complete` if stale). Reviewed and polished: named checkout step, reuses the sibling `-mix-diff-` cache (job now ~32s vs ~3m21s cold), explicit `contents: read` permission.
- Docs corrected in root + web `AGENTS.md`.
- Gates: web ci green, Web 95.28% (+5.73%), staleness job verified end-to-end in CI.
- Unblocks `fluxvale-1pc.3`.
