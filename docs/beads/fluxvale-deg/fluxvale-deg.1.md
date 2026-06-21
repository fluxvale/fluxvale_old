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
- **JSON:API `included` parsing**: `apps/web/src/api/jsonapi.ts` currently only resolves relationship IDs, not the `included` side of compound documents. The backend auto-includes `:category` and `:app_versions` on App, so extend `jsonapi.ts` with an `included`-lookup helper (resolve by `{type,id}`) so the card can render the category name and latest version without N+1 fetches. Exact API to be finalized in detailed planning.
- **Adapter**: write `appToCatalogItem(app, category, latestVersion): AppCatalogItem` bridging real data to the existing card. `license`/`stars`/`installed` stay empty/optional (out of scope for `.1`; `installed` lands in `.2`).
- **Page structure**: mirror `apps/web/src/pages/pods/index.tsx` — `useRequireAuth()` + `<AuthenticatedLayout>`, three explicit render branches (loading/empty/error/success), `<PageHeader>` + grid. Grid uses `grid-cols-1 sm:grid-cols-2 lg:grid-cols-3` (per `AppCatalogCard.stories.tsx`).
- **Search + filter**: client-side filter over the fetched apps (search by name/tagline, filter by category). The exact control set (SearchInput + category Select/Tabs) to be finalized in detailed planning.
- **Routing + nav**: add `<Route path="/catalog">` in `apps/web/src/App.tsx` (wrapped in `<RouteErrorBoundary>`), and a `catalog` entry in the `NAV` constant in `apps/web/src/components/layout/AppShell.tsx` (icon from `lucide-react`, e.g. `Store`).
- **Tests + stories**: colocated `.test.tsx` (mock `useApps`/`useCategories`, assert loading/empty/grid/error branches, following `pods/index.test.tsx`) and `.stories.tsx` per existing conventions.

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

- **Status:** Planning
- **Claimed at:** (to fill)
