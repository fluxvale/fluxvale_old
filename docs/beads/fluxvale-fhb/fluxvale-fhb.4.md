# fluxvale-fhb.4 — Web: file browser (list, navigate, breadcrumbs, tree/list view)

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-fhb` · **Depends on:** `fluxvale-fhb.3`

## Goal
Build a new `/pods/:id/files` page in `apps/web` that lists directory contents, navigates into subfolders, shows breadcrumbs, and toggles tree vs list view. Read-only foundation.

## Context
Fourth sub-task of the Web File Manager epic. This is the read-only browser that `.5` (file ops) and `.6` (upload) build on top of. Entry point is a "Files" link/tab on the Pod detail page (`apps/web/src/pages/pods/[id].tsx`).

## Decisions
- **TanStack Query** for the list endpoint, with path as the query key (refetch on navigation).
- **View modes:** list (default, dense) and tree (collapsible). Start with list; add tree if time permits within the task.
- **Empty/loading/error states** per existing patterns (see other pod pages).
- **Path state in URL** (`?path=/subdir`) so navigation is shareable and back-button works.

## Scope
- New route `/pods/:id/files` in `apps/web/src/pages/pods/`
- File list component consuming the Files API (`.3`)
- Breadcrumbs, navigation, view toggle
- "Files" entry point on the Pod detail page
- Playwright E2E covering navigation

## Validation
- Playwright: navigate into nested dirs, breadcrumbs update
- Empty-dir state renders correctly
- Loading state renders; error state renders on API failure

## References
- Parent epic: `fluxvale-fhb`
- Depends on: `fluxvale-fhb.3` (Files API)
- Blocks: `fluxvale-fhb.7` (closeout)
- Pod detail page (entry point): `apps/web/src/pages/pods/[id].tsx`
- Catalog page (TanStack Query pattern reference): `apps/web/src/pages/catalog/index.tsx`

## Completion
- **Status:** Planning
- **Claimed at:** —
- **Closed at:** —
- **Merged via:** —
