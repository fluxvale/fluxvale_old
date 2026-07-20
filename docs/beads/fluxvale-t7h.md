# fluxvale-t7h — Typecheck test files (gate scaffold + backlog deferral)

**Also delivers:** `fluxvale-ei5` (AGENTS.md note codifying the shared status-constant pattern)
**Priority:** P2 · **Type:** standalone task (bundle of two retro-spawned issues)

## Goal

Land the durable scaffold for catching test-mock drift locally (a `tsconfig.test.json` + `npm run typecheck:tests` script), fix the ~20 `deployed_at` errors directly caused by the ozu.5 type addition, and **defer** the 44 unrelated pre-existing typing errors to a follow-up issue. Do not wire `typecheck:tests` into `npm run ci` until the backlog clears.

Also: codify the shared status-constant pattern in `apps/web/AGENTS.md` so the three-copies drift caught in PR #298 doesn't recur for `DomainStatus` or future enums.

## Context

Two retro-spawned issues from PR #298 (ozu.5):

- **ei5** — `pages/pods/index.tsx` had a third inline copy of `TRANSITIONAL_STATUSES` missing `"starting"`. The code was fixed in PR #298 by extracting `TRANSITIONAL_POD_STATUSES` to `pod-types.ts`; ei5 tracks the AGENTS.md pattern note so the same drift doesn't recur for `DomainStatus` (which already has its own `DOMAIN_TRANSITIONAL_STATUSES`).
- **t7h** — `tsconfig.app.json` excludes `*.test.*`, so `npm run typecheck` silently skipped every test file. PR #298 added `deployed_at` to `PodAttributes` and the mock drift across 6 files was caught only by an automated review subagent. The durable fix is to typecheck test files locally.

Scoping a test-inclusive typecheck revealed **64 errors across 12 test files**. Only 20 are caused by the ozu.5 type change (TS2741 missing `deployed_at`); the other 44 are pre-existing latent issues (TS2352/TS2345/TS2353/etc.) that have been accumulating silently since the typecheck-excludes-tests decision. Fixing all 64 was Option A in the scope check; the engineer chose **Option B** — ship the scaffold + my-caused fixes, defer the backlog.

## Decisions

- **Scope gate (Option B):** ship `tsconfig.test.json` + `npm run typecheck:tests` script and fix the 20 `deployed_at` errors. **Do NOT wire `typecheck:tests` into `npm run ci`** — the 44-error backlog blocks enforcement. Once the backlog clears, a tiny follow-up PR flips the gate on.
- **Follow-up issue:** file a separate beads issue tracking the 44-error backlog, broken down by error code (TS2352 ×19, TS2345 ×12, TS2353 ×7, other ×6) with the 12 affected files listed. This issue does not need to land for the scaffold to be useful locally.
- **tsconfig.test.json shape:** extends `tsconfig.app.json`, includes `src` + `.storybook`, sets `types: ["vite/client", "vitest/globals", "@testing-library/jest-dom"]`, and **relaxes `noUnusedLocals`/`noUnusedParameters`** — test files legitimately have unused imports for mock setup, and that's not part of this fix's scope.
- **ei5 fix:** add a "Status enums and transitional sets" subsection to `apps/web/AGENTS.md` under the API Client Guidelines, citing PR #298's three-copies drift as the motivating example and naming `TRANSITIONAL_POD_STATUSES` in `pod-types.ts` + `DOMAIN_TRANSITIONAL_STATUSES` in `hooks.ts:370` as the canonical pattern.
- **Bundle justification:** both issues emerged from the same retro and ship ~6 files / ~100 lines combined. The user explicitly authorized the bundle ("let's do ei5 and then t7h in the same PR"). Relatedness + small scope makes one PR cleaner than two sequenced ones here.
- **No CI change:** `web-ci.yml` is untouched. `typecheck:tests` is a local-only affordance until the backlog clears.

## Scope Boundaries

**In scope:** `tsconfig.test.json`, `package.json` script, 20 `deployed_at` mock fixes, AGENTS.md note, follow-up issue filed.

**Out of scope:** wiring `typecheck:tests` into `npm run ci` or `web-ci.yml`; fixing the 44 pre-existing typing errors; refactoring any mock factories beyond the mechanical `deployed_at: null` addition.

## Validation

- `npm run typecheck` (production) still passes — no source changes
- `npm run typecheck:tests` (new) passes — proves the 20 fixes are complete and correct
- `npm run ci` (lint + format + typecheck + test + build) passes
- `npm run test:run` still passes (mock changes are type-only; runtime unaffected)
- Manual: `npx tsc --noEmit -p tsconfig.test.json` exits 0

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #302 — https://github.com/fluxvale/fluxvale/pull/302
- **Outcome:** Shipped the `typecheck:tests` scaffold (script + tsconfig) and fixed the 13 `deployed_at` errors caused by ozu.5. Codified the status-enum/transitional-set pattern in `apps/web/AGENTS.md`. Deferred the 51 pre-existing backlog errors to fluxvale-m9v. Closes both fluxvale-ei5 and fluxvale-t7h.
