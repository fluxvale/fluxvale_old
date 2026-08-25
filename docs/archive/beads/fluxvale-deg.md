# beads Epic: deg — App Catalog Frontend

## Goal

Deliver the user-facing App Catalog for FluxVale: a browsable, searchable grid of deployable apps, plus a one-click deploy flow that creates a Pod from a chosen AppVersion.

## Context

The Catalog Domain backend (`fluxvale-435`, merged via PR #183) exposes three read-only JSON:API resources at `/api/json/{apps,categories,app-versions}`: `Category`, `App`, and `AppVersion`. The `pods.app_version_id` FK already links a Pod to the AppVersion it was deployed from, and the presentational `AppCatalogCard.tsx` component already exists (built ahead of the API).

This epic supersedes the coarse task `fluxvale-5qa` ("App Catalog Frontend — Grid/list view, search, filter, one-click deploy flow"), decomposing it into two independently-shippable, sequentially-ordered sub-tasks so each can land and review on its own.

## Decisions

### Structure
- **New dedicated epic** decomposing `fluxvale-5qa` into two sub-tasks. `fluxvale-5qa` is closed as superseded.
- **2 sub-tasks** at flow granularity: browse (deg.1) then deploy (deg.2). The deploy entry point lives on the browse grid, so they sequence naturally rather than run in parallel.
- Each sub-task ships as its own PR — browse delivers value standalone, and the deploy flow can be refined once real AppVersion shapes are visible in the UI.

### Seed data is out of scope
- Catalog seed data is handled in a **separate epic** (per engineer, 2026-06-21). `deg.1` must therefore render correctly against an empty catalog (solid `EmptyState`) and not assume seed data exists.

### Backend is read-only for the catalog
- The Catalog JSON:API exposes `index`/`get` only (no POST/PATCH/DELETE). Browse is fully supported today. `.2` (deploy) reuses the existing Pod create path + `useDeployPod`; any backend change needed to persist `pods.app_version_id` from the frontend will be scoped minimally and called out during `.2` planning.

### Types are hand-maintained
- The OpenAPI spec does not yet expose complete path schemas (`apps/web/src/api/client.ts:143-145` documents this). Follow the `pod-types.ts` pattern with a new `catalog-types.ts` rather than relying on `generate-types`.

## Sub-task Breakdown

| Issue | Task | Phase | Status | Depends on |
|-------|------|-------|--------|------------|
| `fluxvale-deg.1` | Catalog browse page — types, hooks, JSON:API `included` parsing, `/catalog` route with grid + search + category filter, loading/empty/error states, sidebar nav | 0 — Enabler | open | `fluxvale-435` ✓ (closed) |
| `fluxvale-deg.2` | One-click deploy flow — AppVersion → Pod create adapter, prefill deploy form, "installed" state from Pods↔AppVersions | 1 — Body | open | `fluxvale-deg.1` |

### Dependency graph
```
fluxvale-435 (closed) ──▶ deg.1 (browse) ──▶ deg.2 (deploy)
```

## Scope

**In scope:**
- Catalog API client + TanStack Query hooks + hand-maintained TypeScript types (`catalog-types.ts`)
- JSON:API compound-document (`included`) parsing for embedded relationships
- `/catalog` browse page: grid view, text search, category filter, loading/empty/error states
- Sidebar navigation entry + route registration
- One-click deploy flow: choose an AppVersion → prefill Pod creation → deploy
- "Installed" state derived from the user's Pods ↔ AppVersions linkage
- Unit tests (Vitest + RTL) and Storybook stories following existing conventions

**Out of scope:**
- Catalog seed data (handled in a separate epic)
- Catalog write endpoints (POST/PATCH/DELETE) — backend is GET-only by design for now
- Backend schema changes unless strictly required by the deploy flow (to be confirmed during `.2` planning)
- Reviews/ratings/stars and license metadata (not in the current backend schema; `AppCatalogCard` fields stay optional/empty)

## References

- Supersedes: `fluxvale-5qa` (closed)
- Backend: `fluxvale-435` (PR #183) — Catalog domain resources; JSON:API router at `apps/platform/lib/flux_vale_web/router.ex:20-29`
- Existing UI: `apps/web/src/components/ui/AppCatalogCard.tsx` (presentational, pre-built)
- Pattern references: `apps/web/src/pages/pods/index.tsx` (list page), `apps/web/src/api/pod-types.ts` (manual types), `apps/web/src/api/hooks.ts` (TanStack hooks), `apps/web/src/api/jsonapi.ts` (JSON:API parsing)

## Validation

Per sub-task, plus overall:
- `npm run ci` passes on every sub-task (lint, format, typecheck, test, build)
- Coverage does not drop vs `main` on either PR
- Manual: `/catalog` renders the grid, search narrows results, category filter works, loading/empty/error branches all reachable
- Manual (`.2`): clicking Deploy from a catalog card creates a Pod that appears in `/pods` and is linked to the chosen AppVersion

## Completion

- **Status:** Closed
- **Started at:** 2026-06-21
- **Closed at:** 2026-06-22
- **Sub-tasks:** 3/3 complete (100%)
- **Outcome:** Delivered the end-to-end App Catalog Frontend — browsable/searchable catalog grid, app picker with prefill + `app_version_id` linkage, and installed-state CTA wiring. Merged via PRs #191 (deg.1), #197 (deg.2), #198 (deg.3).
