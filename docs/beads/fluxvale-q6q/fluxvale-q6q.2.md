# Rework create pod form — catalog-only, region radio, derived fields

## Goal

Rework `CreatePodForm` so users must select a catalog app (no custom image option), image and port fields are removed (derived server-side from the AppVersion), and the cluster dropdown is replaced with an EU-only region radio using the existing `RegionPicker` component.

## Context

Second child (body) of epic `fluxvale-q6q` (Rework create pod flow). Depends on `fluxvale-q6q.1` (backend: derive image/port from AppVersion + region→cluster resolution). The backend must accept the new payload shape (app_version_id + region, no image/port/cluster_id) before the frontend can send it.

The current `CreatePodForm.tsx` (429 lines) has:
- An optional catalog app picker with a "None (custom image)" option
- Free-form `image` and `port` inputs (prefilled when an app is selected)
- A `cluster_id` Select dropdown listing clusters as `{name} ({region})`
- A zod schema validating image (Docker regex), port (1-65535), cluster_id (uuid)

The `RegionPicker.tsx` component (108 lines) is a radio card grid built to the design system but currently unused. It takes `regions: Region[]` where `Region = { id, label, tag, city?, disabled?, recommended? }`.

## Decisions

### Catalog-only (remove custom path)

Remove the "None (custom image)" option from the catalog app Select. Make catalog app selection required — the form cannot be submitted without an app selected. Remove the `selectedAppId` state's "empty = custom" path; default to requiring a selection.

### Remove image and port fields

Remove the `image` Input (L244-249) and `port` Input (L252-259) from the form. Remove them from the zod schema. Remove the Docker image regex validation. The image and port are now derived server-side from the AppVersion (via `fluxvale-q6q.1`).

The `prefillFromApp` function no longer needs to set image/port — it still sets cpu_cores, memory_mb, storage_gb, and env_vars from the AppVersion defaults.

### Region radio (replace cluster dropdown)

Replace the `cluster_id` Select (L262-308) with the `RegionPicker` component:
- Render a single region: `{ id: "eu", label: "EU", tag: "Frankfurt", recommended: true }` (or similar)
- Other regions can be shown as `{ disabled: true, tag: "Soon" }` to signal future availability
- The selected region ("eu") is sent as `region` in the payload instead of `cluster_id`

Remove the `useClusters()` hook from the form (no longer needed). Remove the cluster loading/error states.

### Payload update

Change `CreatePodPayload` (`pod-types.ts`):
- Remove `image`, `port`, `cluster_id` from the required fields
- Add `region: string` and `app_version_id: string` (now required from the frontend's perspective)

The `onSubmit` function sends `{ name, cpu_cores, memory_mb, storage_gb, env_vars, app_version_id, region: "eu" }`.

### Zod schema

New schema: `name` (min 1), `cpu_cores`, `memory_mb`, `storage_gb`, `env_vars`. No `image`, `port`, or `cluster_id`. The catalog app selection is tracked in local state (as it is now), not in the zod schema — but the submit handler validates that an app is selected before allowing submission.

### Tests

Update `CreatePodForm.test.tsx`:
- Remove tests for custom image entry / "None" option
- Remove tests for image/port field rendering
- Add test: form requires catalog app selection (cannot submit without one)
- Update payload assertions: verify `app_version_id` and `region` are sent, not `image`/`port`/`cluster_id`
- Remove cluster dropdown tests; add region radio rendering test

## Scope Boundaries

**In scope:** CreatePodForm rework (catalog-only, remove image/port, region radio), payload/types update, test updates.

**Out of scope:** Backend changes (→ `fluxvale-q6q.1`), pod detail page, pod list page, Storybook stories for RegionPicker (already exist).

## References

- Parent epic: `fluxvale-q6q`
- Depends on: `fluxvale-q6q.1` (backend contract: region param + derive image/port)
- Frontend: `features/pods/components/CreatePodForm.tsx`, `components/ui/RegionPicker.tsx`, `api/pod-types.ts` (`CreatePodPayload`), `api/hooks.ts` (`useClusters`)
- Tests: `features/pods/components/CreatePodForm.test.tsx`

## Validation

- `npm run ci` passes; coverage does not drop vs main
- Tests cover: catalog app required, region radio renders (EU), payload sends app_version_id + region (not image/port/cluster_id), prefill still works for cpu/memory/storage/env_vars
- Manual: form flow works end-to-end (select app → adjust resources → deploy)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-23
- **Closed at:** 2026-06-23
- **Merged via:** PR #205
- **Outcome:** Create pod form reworked to catalog-only with RegionPicker (EU). Removed image/port/cluster_id fields, added required app selection + region radio. Payload sends app_version_id + region. 459 tests, 95.27% coverage.
