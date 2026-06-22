# beads Task: deg.3 — Installed state + catalog CTA wiring

## Goal

Derive an "installed" state for each catalog app from the user's Pods (via the `app_version_id` linkage), flip the catalog card CTA from "Install" to "Open", and wire both CTAs: "Install" deep-links into the pod create form with the app preselected; "Open" navigates to the deployed Pod's detail page.

## Context

Fourth child (split from the original `fluxvale-deg.2`) of epic `fluxvale-deg` (App Catalog Frontend). This is the **read side** of the AppVersion→Pod linkage: it reads the `app_version_id` that `fluxvale-deg.2` starts sending and reflects "installed" state on the catalog grid.

It sequences after `fluxvale-deg.2` (app picker + prefill + `app_version_id`), the **write side**. The catalog "Install" CTA depends on `fluxvale-deg.2`'s `?app=<appId>` query-param preselect to deep-link into the form.

The backend already auto-includes `:app_version` on each Pod (`pod.ex:75`), so the frontend can read `app_version_id` from the pod list without extra endpoints. This is a **frontend-only** task.

`fluxvale-deg.1` (catalog browse page) delivered the grid, `appToCatalogItem` adapter, and the `AppCatalogCard` (with `installed`/`onInstall`/`onOpen` props already present but `installed` always undefined). This task fills in the `installed` derivation and wires the CTAs.

## Decisions

### `installed` state derivation

**Choice:** Fetch the user's pods alongside the catalog apps, derive `installed` per app by joining through `app_version_id`.

**Impl:**
1. Add `appVersionId?: string` to `PodWithRelationships` (`pod-types.ts`).
2. Update `usePods`/`usePod` in `hooks.ts` to extract the `app_version` relationship: `withRelationships(r, { cluster: "clusterId", app_version: "appVersionId" })`. The backend already auto-includes `:app_version` (`pod.ex:75`).
3. New pure helper in `pages/catalog/adapter.ts`:

   ```ts
   buildInstalledState(apps: CatalogApp[], pods: PodWithRelationships[]): {
     installedAppIds: Set<string>;
     appIdToPodId: Map<string, string>;  // for "Open" navigation
   }
   ```

   Logic: for each pod with an `appVersionId`, find the app that owns that AppVersion (via `apps[*].appVersions[*].id`), then mark that app installed and record `appId → podId`. If multiple pods map to the same app, keep the most recently `inserted_at` pod for the "Open" target.
4. The catalog page calls `usePods()` (no polling needed here), computes `buildInstalledState`, and threads `installed` + `onOpen` into each card via the adapter.

**Fail-safe:** If `usePods` errors or is loading, `installed` defaults to `false` — cards show "Install" (never block the catalog on pod data).

### "Install" CTA behavior

`onInstall(appId)` → navigate to `/pods/new?app=<appId>`. This deep-links into the `CreatePodForm` (from `fluxvale-deg.2`), which reads the `app` query param and preselects + prefills on mount. (Replaces the `fluxvale-deg.1` placeholder that navigated to `/pods/new` with no param.)

### "Open" CTA behavior

When `installed`, the card's "Open" button calls `onOpen(appId)` → the catalog page looks up `appIdToPodId.get(appId)` and navigates to `/pods/:podId`.

### `appToCatalogItem` signature

Extend to accept an `installed` boolean: `appToCatalogItem(app, installed)`. The catalog page passes the per-app derived value.

### Edge cases

- **Multiple pods for one app:** "Open" targets the most recently inserted pod (see `buildInstalledState` above).
- **Pod in `error` status still counts as installed** — the user can "Open" it to see/retry. Once deleted, it's gone from the list and `installed` flips back to false.

### Tests

- `pages/catalog/adapter.ts` → new `adapter.test.ts`: `appToCatalogItem` with `installed` flag; `buildInstalledState` (installed detection, appId→podId mapping, multi-pod tie-break, empty inputs).
- `pages/catalog/index.test.tsx`: update to mock `usePods` — assert card shows "Install" + navigates to `/pods/new?app=<id>` when not installed; card shows "Open" + navigates to `/pods/:id` when installed; fail-safe (pods error → "Install").

### Out of scope

- App picker + prefill + sending `app_version_id` → `fluxvale-deg.2`
- Multi-version picker
- Upgrade/rollback flows
- Backend changes

## Scope Boundaries

**In scope:** `installed` state computation (types + hooks + adapter), catalog CTA wiring (Install→`/pods/new?app=`, Open→`/pods/:id`), tests.

**Out of scope:**
- App picker + prefill → `fluxvale-deg.2`
- Multi-version picker
- Upgrade/rollback flows
- Backend changes

## References

- Parent epic: `fluxvale-deg`
- Depends on: `fluxvale-deg.2` (app picker + prefill + `app_version_id`)
- Backend: `:app_version` auto-included on Pods (`pod.ex:75`); `pods.app_version_id` FK
- Frontend:
  - `apps/web/src/api/hooks.ts` (`usePods`, `usePod`)
  - `apps/web/src/api/pod-types.ts` (`PodWithRelationships`)
  - `apps/web/src/pages/catalog/adapter.ts` + `index.tsx`
  - `apps/web/src/components/ui/AppCatalogCard.tsx` (`installed`/`onInstall`/`onOpen`)

## Validation

- `npm run ci` passes (lint + format + typecheck + test + build); coverage does not drop vs `main`
- Vitest covers: `buildInstalledState` logic, catalog card Install→`/pods/new?app=`, Open→`/pods/:id`, fail-safe on pods error
- Manual: after deploying an app (via `fluxvale-deg.2`), its catalog card flips to "Open"; clicking "Open" lands on the Pod detail page

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-22
- **Merged via:** PR #198
- **Outcome:** Derived installed state for catalog apps from the user's pods via `app_version_id`. Catalog cards flip from Install to Open when deployed; Install deep-links to `/pods/new?app=<id>`, Open navigates to the most recently inserted pod detail page. Fails safe to Install when pod data is unavailable. Added `buildInstalledState` helper with a deterministic pod-id tie-break for equal timestamps. Covered by 23 tests.
