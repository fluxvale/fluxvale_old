# beads Task: deg.1 — Catalog browse page

## Goal

Build the browsable App Catalog page at `/catalog`: a grid of deployable apps with text search and category filter, backed by the existing Catalog JSON:API, reusing the pre-built `AppCatalogCard` component.

## Context

First child of epic `fluxvale-deg` (App Catalog Frontend). Depends on the Catalog Domain backend (`fluxvale-435`, merged via PR #183), which exposes read-only JSON:API endpoints at `/api/json/{apps,categories,app-versions}` for `Category`, `App`, and `AppVersion`.

The presentational `apps/web/src/components/ui/AppCatalogCard.tsx` already exists with an `AppCatalogItem` interface, but is not yet wired to any page or API. This task builds the data layer and the page that consumes it. It is the enabler for `fluxvale-deg.2` (one-click deploy), which adds the deploy entry point on top of this grid.

Catalog seed data is **out of scope** (separate epic), so the page must render a solid `EmptyState` when the catalog is empty.

## Decisions

- **Manual types over generated**: follow the `pod-types.ts` pattern with a new `apps/web/src/api/catalog-types.ts` (`CategoryAttributes`, `AppAttributes`, `AppVersionAttributes`, `AppWithRelationships`, etc.). The OpenAPI spec does not yet expose complete path schemas (`apps/web/src/api/client.ts:143-145`).
- **API client**: extend the `api` object in `apps/web/src/api/client.ts` with a `catalog` group (`categories.list/get`, `apps.list/get`, `appVersions.list/get`), all GET-only, `Accept: application/vnd.api+json`, hitting `/json/{categories,apps,app-versions}`.
- **TanStack hooks**: add a `catalog` branch to `queryKeys` and `useCategories`/`useApps`/`useApp` hooks in `apps/web/src/api/hooks.ts`. Use `withRelationships(r, { category: "categoryId" })` for apps.
- **JSON:API `included` parsing** (resolved): extend `apps/web/src/api/jsonapi.ts` with a compound-document index. Add:
  - `IncludedIndex` type (a `Map` keyed by `${type}:${id}`)
  - `buildIncludedIndex(included?: JsonApiResource<unknown>[]): IncludedIndex`
  - `getIncluded<T>(index, type, id): JsonApiResource<T> | undefined`
  The backend auto-includes `:category` and `:app_versions` on each App, so the page builds one index from `response.included` and resolves each app's category name and latest version without N+1 fetches.
- **Adapter** (resolved): a pure `appToCatalogItem(app, categoryName, latestVersion): AppCatalogItem` living alongside the page (or in `catalog-types.ts`). `license`/`stars` left undefined (no backend fields). `installed` stays `undefined` in `.1` → cards render "Install".
- **Latest version** (resolved): from the app's included `app_versions`, pick the one with the newest `published_at` (fall back to `inserted_at`); render its `version` string. If none, omit the version badge.
- **Install CTA in `.1`** (resolved): wire `onInstall` to navigate to the existing `/pods/new` page as a placeholder destination. `deg.2` upgrades this to the AppVersion-prefilled one-click deploy.
- **Page structure** (resolved): mirror `apps/web/src/pages/pods/index.tsx` — `useRequireAuth()` + `<AuthenticatedLayout>`, three explicit render branches (loading/empty/error/success), `<PageHeader>` + grid. Grid uses `grid-cols-1 sm:grid-cols-2 lg:grid-cols-3` (per `AppCatalogCard.stories.tsx`).
- **Search control** (resolved): `Input` with a leading `Search` icon (lucide), placeholder "Search apps…". Client-side filter on `name` + `tagline`, case-insensitive.
- **Category filter** (resolved): `Tabs` with an "All" tab + one tab per category (sorted by name), single-select. Switch to `Select` later if the category count grows beyond ~6.
- **Routing + nav** (resolved): add `<Route path="/catalog">` in `apps/web/src/App.tsx` (wrapped in `<RouteErrorBoundary>`), and a `catalog` entry in the `NAV` constant in `apps/web/src/components/layout/AppShell.tsx` (icon from `lucide-react`, e.g. `Store`).
- **Hooks location** (resolved): add `queryKeys.catalog` + `useApps` to `apps/web/src/api/hooks.ts` (matching the existing centralized-hooks pattern), not a new feature dir. The page derives the category-filter tabs from the resolved apps' categories (unique + sorted), so no separate `useCategories` fetch is needed — this avoids showing empty categories as filter tabs and avoids dead code. `useApp(id)`/`useCategories` deferred until a consumer needs them.
- **Tests** (resolved): colocated `pages/catalog/index.test.tsx` — mock `useApps`/`useCategories`, assert loading / empty / error+retry / success (grid render + search narrowing + category filtering), following `pages/pods/index.test.tsx`. Add unit tests for `buildIncludedIndex`/`getIncluded` in `jsonapi.test.ts`.

## Scope Boundaries

**In scope:** types, API client extension, hooks, JSON:API `included` helper, adapter, `/catalog` page, route, nav entry, tests, stories.

**Out of scope:**
- One-click deploy flow and "installed" state → `fluxvale-deg.2`
- Catalog seed data → separate epic
- Catalog write endpoints (POST/PATCH/DELETE)
- Stars/license rendering (no backend fields)

## References

- Parent epic: `fluxvale-deg`
- Backend: `fluxvale-435` (PR #183)
- Pattern refs: `apps/web/src/pages/pods/index.tsx`, `apps/web/src/api/pod-types.ts`, `apps/web/src/api/hooks.ts`, `apps/web/src/api/jsonapi.ts`, `apps/web/src/components/ui/AppCatalogCard.tsx`
- Nav: `apps/web/src/components/layout/AppShell.tsx:28-41` (`NAV` constant)
- Router: `apps/web/src/App.tsx`

## Validation

- `npm run ci` passes (lint + format + typecheck + test + build)
- Coverage does not drop vs `main`
- Vitest tests cover loading, empty, error+retry, and success (grid render + search/filter behavior)
- Manual: `/catalog` renders the grid, search narrows results, category filter works

## Completion

- **Status:** In PR
- **Claimed at:** 2026-06-21
- **Implementation notes:**
  - `apps/web/src/api/jsonapi.ts` — added `IncludedIndex`, `buildIncludedIndex`, `getIncluded` (compound-document lookup), with unit tests.
  - `apps/web/src/api/catalog-types.ts` — `CategoryAttributes`/`AppAttributes`/`AppVersionAttributes`/`CatalogApp`.
  - `apps/web/src/api/client.ts` — `api.catalog.{apps,categories,appVersions}` (GET-only, JSON:API, `?include=category,app_versions`).
  - `apps/web/src/api/hooks.ts` — `queryKeys.catalog.apps` + `useApps` (resolves category + appVersions from `included`; versions sorted newest-first).
  - `apps/web/src/pages/catalog/{index.tsx,adapter.ts,index.test.tsx}` — grid + search + category-filter Tabs, loading/empty/error branches, install→`/pods/new` placeholder.
  - `apps/web/src/App.tsx`, `apps/web/src/components/layout/AppShell.tsx` — `/catalog` route + `Store` nav entry.
- **Validation results:** `npm run ci` passes (lint, format, typecheck, 444 tests, build). Quality gate: Web 94.60% (main 89.55%, +5.06%), patch coverage clean.
