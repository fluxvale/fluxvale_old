# fluxvale-0t1.6 — Catalog UX polish: icons, screenshots, search/filter edge cases

**Type:** task · **Priority:** P2 · **Parent:** `fluxvale-0t1` · **Depends on:** `0t1.2`, `0t1.3`, `0t1.4`, `0t1.5`

## Goal
Polish the catalog browse experience once all five apps are present.

## Context
Catalog UI exists at `apps/web/src/pages/catalog/` (`index.tsx`, `adapter.ts`, `AppCatalogCard.tsx`). This hardens presentation and edge cases after the seeds land.

## Scope
- App icons + screenshots/assets per app (consistent aspect, lazy-loaded).
- Version badges, category chips; installed-state correctness (newest-pod resolution edge cases in `adapter.ts`).
- Empty/loading/error states; search + filter interactions; responsive grid.

## Validation
- All five apps render with assets; filter/search correct; no layout regressions; visual review passes.

## References
- `apps/web/src/pages/catalog/index.tsx`, `catalog/adapter.ts`, `components/ui/AppCatalogCard.tsx`.

## Completion
- [ ] _to be filled on completion_
