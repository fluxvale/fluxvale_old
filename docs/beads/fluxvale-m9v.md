# beads Task: m9v — Clear test-file typecheck backlog (enable typecheck:tests in CI)

## Goal

Clear the 51 pre-existing TypeScript errors surfaced by `npm run typecheck:tests` across 12 web test files, then wire `typecheck:tests` into `npm run ci` so future test/type drift fails fast in CI.

## Context

PR `ei5+t7h` added `tsconfig.test.json` + the `npm run typecheck:tests` script so mock drift is caught locally. Running it on `main` surfaces **51 pre-existing type errors** (accumulated silently, not caused by that PR) across 12 test files. Because they exist, `typecheck:tests` is deliberately **not** wired into `npm run ci` — so the gate isn't enforced, and the debt keeps growing. This task clears the backlog and closes the gate.

Scope is entirely `apps/web/src/**` test files + the `ci` script in `apps/web/package.json` (and `.github/workflows/web-ci.yml` if it invokes steps individually rather than via `npm run ci`). No backend, no infra, no live servers.

## Decisions

### Fix strategy: migrate to existing mock factories, not widen casts

The `createMockQuery()` / `createMockMutation()` factories in `src/test/utils.tsx:125,162` already exist and provide complete TanStack Query result shapes (all union-discriminant fields: `context`, `isPaused`, `dataUpdatedAt`, etc.). Most TS2352/TS2345 errors come from hand-rolled `{ mutateAsync, isPending } as ReturnType<...>` casts that can't satisfy the discriminated union. The durable fix is to **route these through the factories** and override only the fields the test cares about, rather than papering over with `as unknown as`.

Where a mock legitimately diverges from the real type and tightening it would obscure the test, `as unknown as` is acceptable — but factory migration is preferred.

### Error-bucket plan (51 errors → 5 patterns)

| Pattern (code) | Count | Fix |
| --- | --- | --- |
| **TS2352** mock cast missing union fields (`context`, `isPaused`, …) | 19 | Replace hand-rolled casts with `createMockMutation()` / `createMockQuery()` overrides. Bulk in `CreatePodForm.test.tsx` (12) + `PodActions.test.tsx` (6). |
| **TS2345** assignability | 12 | Tighten mocks: `dashboard.test.tsx` `useRequireAuth` mock add `isError`/`error` (6); `utils.tsx` override-typing (2); logout mutation TData mismatch (1); misc. |
| **TS2741** `configurable_env_vars` missing | 7 | Add `configurable_env_vars: {}` to `AppVersionAttributes` mocks in catalog tests. |
| **TS2353** stale props on real types | 7 | Remove stale fields: `image` from `CreatePodPayload`/`UpdatePodPayload` mocks (4, in `client.test.ts` + `hooks.test.ts`); `inserted_at` from `User` mocks (3, in `AppShell.test.tsx` + `AuthenticatedLayout.test.tsx`). Verify nothing reads them first. |
| **TS2348 / TS2339 / TS2322 / TS1117** vi.mock typing + dup prop | 6 | Per-spot: typed mock factories (`hooks.test.ts`), `vi.fn()` assignability (`AppShell.test.tsx`), duplicate object key (`PodEnvVarEditor.test.tsx`). |

### Ordering

1. Fix `src/test/utils.tsx` first (the 2 errors there weaken the factories everyone relies on).
2. Then per-file, largest-impact first: `CreatePodForm.test.tsx` → `hooks.test.ts` → `dashboard.test.tsx` → `PodActions.test.tsx` → catalog tests → layout tests → remaining.
3. After all 51 clear: add `typecheck:tests` to `npm run ci` (after `typecheck`, before `test:coverage`); check `web-ci.yml` for individual-step invocation.
4. Run full `npm run ci` to confirm green end-to-end.

### Scope boundaries

- **In:** the 12 affected test files, `src/test/utils.tsx`, `apps/web/package.json` (`ci` script), possibly `.github/workflows/web-ci.yml`.
- **Out:** production source under `src/**` (unless a "stale prop" removal reveals a real production bug — then flag, don't silently fix). No test-behavior changes; runtime assertions stay identical.

### Risk

Low. These are type-only errors; runtime test behavior is unchanged. The stale-field removals (`image`, `inserted_at`) are fields the runtime already ignores (they're not on the payload type the API client sends).

## References

- Beads issue: `fluxvale-m9v`
- Mock factories: `apps/web/src/test/utils.tsx:125` (`createMockQuery`), `:162` (`createMockMutation`), `:197` (`createMockMe`), `:211` (`createMockLogout`)
- CI script: `apps/web/package.json` (`ci`), `.github/workflows/web-ci.yml`
- PR that added the scaffold: `ei5+t7h`

## Validation

- `cd apps/web && npm run typecheck:tests` → **exits 0, no output** (down from 51 errors).
- `cd apps/web && npm run typecheck` → exits 0 (production types unaffected).
- `cd apps/web && npm run test:run` → **626/626 passed** (no runtime regressions; type-only edits).
- `cd apps/web && npm run ci` → **green end-to-end** with `typecheck:tests` wired in (after `typecheck`, before `test:coverage`).
- `web-ci.yml` `lint-and-typecheck` job now runs `npm run typecheck:tests` as its own step.
- One Prettier reflow needed on `hooks.test.ts` after the mockImplementation rewrites — applied.

## Completion

- **Status:** Closed (PR open, awaiting review/merge)
- **Claimed at:** 2026-08-06
- **Merged via:** PR #326 — https://github.com/fluxvale/fluxvale/pull/326
- **Files touched (13):** `src/test/utils.tsx`, `src/api/hooks.test.ts`, `src/api/client.test.ts`, `src/features/pods/components/CreatePodForm.test.tsx`, `src/features/pods/components/PodActions.test.tsx`, `src/features/pods/components/PodEnvVarEditor.test.tsx`, `src/features/domains/components/DomainCard.test.tsx`, `src/pages/dashboard.test.tsx`, `src/pages/catalog/adapter.test.ts`, `src/pages/catalog/index.test.tsx`, `src/components/layout/AppShell.test.tsx`, `src/components/layout/AuthenticatedLayout.test.tsx`, `apps/web/package.json`, `.github/workflows/web-ci.yml`
