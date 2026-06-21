# beads Task: deg.2 — One-click deploy flow

## Goal

Enable a user to deploy an app straight from the catalog grid: choosing an `AppVersion` prefills and submits Pod creation, and the catalog card reflects an "installed" state when one of the app's versions is already deployed.

## Context

Second child of epic `fluxvale-deg` (App Catalog Frontend). Sequences after `fluxvale-deg.1` (Catalog browse page), which delivers the grid, data layer, and JSON:API parsing this task builds on.

The backend already provides the linkage: `pods.app_version_id` FK (added in the `fluxvale-435` migration) ties a Pod to the `AppVersion` it was deployed from, and `apps/web/src/api/hooks.ts` already exposes a `useDeployPod` mutation. `AppCatalogCard`'s `installed` prop flips the CTA from "Install" to "Open". This task wires those pieces together end-to-end.

**Backend is complete (confirmed 2026-06-21):** the Pod resource's `create` action already accepts `:app_version_id` (`pod.ex:104-115`), exposes `POST /api/json/pods` (`pod.ex:63`), and auto-includes `:app_version` (`pod.ex:75`). The `pods.app_version_id` FK + `belongs_to :app_version` (`pod.ex:453`) are in place. This task is **frontend-only** — it sends `app_version_id` in the create payload and derives "installed" from it.

## Decisions

_To be refined during detailed planning._ Initial direction:

- **Adapter**: extend the `.1` adapter to compute `installed` by checking whether any of the user's Pods reference an `AppVersion` belonging to this App (via `pods.app_version_id`). Requires the Pod list to be available alongside the catalog (e.g. `usePods` + an index by `app_version_id`).
- **Deploy entry point**: click "Install" on a card opens a deploy route/modal prefilling the existing `CreatePodForm` (or a dedicated deploy component) from the AppVersion's defaults (`image`, `port`, `default_env_vars`, `default_cpu_cores`, `default_memory_mb`, `default_storage_gb`). Decide modal vs. dedicated route during planning.
- **Backend confirmation needed**: ~~verify whether the Pod create action accepts `app_version_id` as an input today~~ **Confirmed** — `pod.ex:104-115` accepts `:app_version_id` on create, and `POST /api/json/pods` is exposed. No backend change required; this is a frontend-only task.
- **Open vs Install CTA**: when `installed`, "Open" navigates to the deployed Pod's detail page (`/pods/:id`).

## Scope Boundaries

**In scope:** `installed` state computation, deploy entry point, AppVersion → Pod prefill, CTA flip, tests.

**Out of scope:**
- Catalog browse page itself (types/hooks/grid/route) → `fluxvale-deg.1`
- Multi-version picker UI (show only latest published version initially, unless planning reveals it's trivial)
- Upgrade/rollback flows

## References

- Parent epic: `fluxvale-deg`
- Depends on: `fluxvale-deg.1`
- Backend linkage: `pods.app_version_id` FK (migration `20260621001515_add_catalog_domain.exs`)
- Frontend refs: `apps/web/src/api/hooks.ts` (`useDeployPod`), `apps/web/src/components/ui/AppCatalogCard.tsx` (`installed`/`onInstall`/`onOpen` props), `apps/web/src/features/pods/` (existing CreatePodForm)

## Validation

- `npm run ci` passes; coverage does not drop vs `main`
- Vitest tests cover the Install→deploy→installed transition and the Open→navigate behavior
- Manual: clicking Install from a catalog card creates a Pod that appears in `/pods` and is linked to the chosen AppVersion; the card flips to "Open"

## Completion

- **Status:** Planning
- **Claimed at:** (to fill)
