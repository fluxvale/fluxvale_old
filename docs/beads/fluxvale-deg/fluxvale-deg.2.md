# beads Task: deg.2 — App picker in pod create form

## Goal

Add an optional **app selector** to the existing `CreatePodForm` so a user can pick a catalog app and have the form prefilled from that app's latest `AppVersion` defaults. Selecting an app also sends `app_version_id` on pod create, linking the Pod to its source AppVersion.

## Context

Third child (split from the original `fluxvale-deg.2`) of epic `fluxvale-deg` (App Catalog Frontend). This is the **write side** of the AppVersion→Pod linkage: it lets a user deploy a catalog app from `/pods/new` (or via a `?app=<appId>` deep link) and persists the link via `app_version_id`.

It sequences before `fluxvale-deg.3` (installed state + catalog CTA wiring), the **read side** — deriving "installed" from the `app_version_id` this task starts sending.

The backend is already complete: the Pod resource's `create` action accepts `:app_version_id` (`pod.ex:104-115`), and `POST /api/json/pods` is exposed (`pod.ex:63`). This is a **frontend-only** task.

`fluxvale-deg.1` (catalog browse page) already delivered `useApps()` (resolves each app's `appVersions`, sorted newest-first), `catalog-types.ts` (`AppVersionAttributes`), and the `AppCatalogCard`. This task consumes `useApps()` inside the pod form rather than on the catalog page.

## Decisions

### Two converging entry points (PikaPods-style)

Both the catalog and the pod-create form can launch a catalog app deploy, and both converge on this same `CreatePodForm`:

- **Form entry (this task):** user opens `/pods/new`, picks an app from the dropdown (optional). Selecting an app prefills the defaults.
- **Catalog entry (wired in `fluxvale-deg.3`):** card "Install" → navigates to `/pods/new?app=<appId>`. The form reads the `app` query param on mount and preselects that app.
- **Custom image:** picking no app leaves the form as-is — manual image deploy, no `app_version_id` sent.

**Rationale:** one form, one source of truth for prefill. Avoids a redundant deploy page/route, keeps the catalog as a launchpad, and preserves the existing custom-image flow.

### App picker field

**Choice:** Add an optional **app selector** (`Select`) at the top of `CreatePodForm`, populated from `useApps()` — only apps that have at least one `AppVersion` appear.

- The picker is **optional** (deploy a custom image with no app selected — existing flow unchanged).
- `useApps()` already sorts each app's `appVersions` newest-first by `published_at ?? inserted_at`; the picker uses the first (latest) version for prefill.
- Loading state: picker shows "Loading…" while `useApps` is in flight; other fields remain usable.
- Label: "Catalog app (optional)".

### Prefill on app selection

Selecting an app prefills from its latest `AppVersion`:

| AppVersion field                     | Form field   |
| ------------------------------------ | ------------ |
| `image`                              | `image`      |
| `port`                               | `port`       |
| `default_cpu_cores` (string → Number) | `cpu_cores`  |
| `default_memory_mb`                  | `memory_mb`  |
| `default_storage_gb`                 | `storage_gb` |
| `default_env_vars`                   | `env_vars`   |

- **Prefilled fields stay editable** (user can tweak resources after picking an app).
- **Pod `name` stays blank** (no good default; backend requires uniqueness via slug).
- Use react-hook-form `setValue` to apply the prefill when the picker changes (not `defaultValues`, because the selection happens after mount).

### `?app=<appId>` query-param preselect

On mount, read `app` from the URL search params (via `useSearchParams`). If present and the app exists in the `useApps()` data, set the picker to that app and trigger the prefill. This is the deep-link target for `fluxvale-deg.3`'s catalog "Install" CTA. If the app id is not found, the picker stays unselected (graceful — behaves like a manual deploy).

### `app_version_id` in the create payload

- Add optional `app_version_id?: string` to `CreatePodPayload` (`pod-types.ts`).
- The form tracks the selected app's latest AppVersion id (updated whenever the picker changes).
- `app_version_id` is sent **whenever an app is selected**, regardless of subsequent edits to image/resources — the deploy is "sourced from" that version.
- `api.pods.create` already sends `attrs` verbatim as JSON:API attributes — no client change needed.

### Edge cases

- **App in query param not found / no AppVersion:** picker stays unselected; form behaves like a manual deploy (no prefill, no `app_version_id`).
- **`useApps` errors:** picker shows an error state / is disabled; the rest of the form still works for manual deploys.

### Tests

- `features/pods/components/CreatePodForm.test.tsx`: extend to cover —
  - app picker renders with catalog apps (loading → populated);
  - selecting an app prefills image/port/resources/env-vars;
  - arriving with `?app=<id>` preselects + prefills on mount;
  - submit includes `app_version_id` when an app is selected, omits it when not;
  - custom-image flow (no app) unchanged (regression).

### Out of scope

- `installed` state derivation + catalog CTA wiring → `fluxvale-deg.3`
- Multi-version picker UI (uses latest published version only)
- Upgrade/rollback flows
- Backend changes (confirmed unnecessary)

## Scope Boundaries

**In scope:** app picker in `CreatePodForm`, prefill from AppVersion, `?app=` query-param preselect, `app_version_id` in `CreatePodPayload`, tests.

**Out of scope:**
- `installed` state + catalog CTA wiring → `fluxvale-deg.3`
- Multi-version picker UI
- Upgrade/rollback flows
- Backend changes

## References

- Parent epic: `fluxvale-deg`
- Sequenced before: `fluxvale-deg.3` (installed state + catalog CTA)
- Depends on: `fluxvale-deg.1` (✓ closed, PR #187) — `useApps`, `catalog-types.ts`
- Backend: Pod create accepts `:app_version_id` (`pod.ex:104-115`); `POST /api/json/pods` (`pod.ex:63`)
- Frontend:
  - `apps/web/src/features/pods/components/CreatePodForm.tsx` (primary edit target)
  - `apps/web/src/api/hooks.ts` (`useApps`)
  - `apps/web/src/api/pod-types.ts` (`CreatePodPayload`)
  - `apps/web/src/api/catalog-types.ts` (`CatalogApp`, `AppVersionAttributes`)

## Validation

- `npm run ci` passes (lint + format + typecheck + test + build); coverage does not drop vs `main`
- Vitest covers: app picker prefill, `?app=` preselect, `app_version_id` in payload, custom-image flow unchanged
- Manual: selecting an app in `/pods/new` prefills the form; submitting creates a Pod linked to the chosen AppVersion; visiting `/pods/new?app=<id>` preselects the app

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-22
- **Closed at:** 2026-06-22
- **Merged via:** PR #192
- **Outcome:** Added an optional catalog app picker to `CreatePodForm` — selecting an app prefills image/port/resources/env-vars from its latest `AppVersion` and sends `app_version_id` on pod create. `/pods/new` reads `?app=<id>` for deep-link preselection. Also split the original `deg.2` into `deg.2` (this PR) + `deg.3` (installed state + catalog CTA, next).
- **Validation results:** `npm run ci` passes (lint, format, typecheck, 451 tests, build). Web coverage 95.18% (+5.63% vs main). Patch coverage clean. Automated code review: 4 findings addressed (nearest-option snapping, "None" clear option, isAppsError rename, shouldValidate/shouldDirty).
