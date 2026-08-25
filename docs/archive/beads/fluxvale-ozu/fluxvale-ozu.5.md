# fluxvale-ozu.5 — Surface real readiness to the UI

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Body · **Deps:** `fluxvale-ozu.3`, `fluxvale-ozu.4`

## Goal

Make the UI reflect real readiness: regenerate `types.ts` for any new status state/fields, poll until a Pod is truly ready, and surface starting/crash-loop states so users never see a green "Running" badge before the app can serve traffic.

## Context

Body task; depends on `.3` (so `:deploying` is observable) and `.4` (real readiness state/fields). Today the frontend polls only during transitional states `["pending","deploying"]` (`hooks.ts:40`) and stops the moment it sees `:running` — which `.4` makes honest, but the UI must treat the new `:starting` state as transitional and keep polling, plus render it and any conditions.

## Decisions

- **No backend changes / no types regen.** `.4` already regenerated `apps/web/src/api/types.ts` to include `:starting` and `deployed_at`. The committed file matches a clean rebuild, so `types-staleness` passes without action.
- **Manual types in `pod-types.ts` are the actual edit surface** — they are NOT auto-regenerated and were not updated by `.4`. `PodStatus` union is missing `"starting"`; `PodAttributes` is missing `deployed_at`. Both must be added by hand.
- **`available_replicas` / conditions are NOT exposed publicly** by `.4` (the reconciler reads K8s conditions but doesn't persist them to the Pod). Only `status_message` (already rendered on `[id].tsx`) and `deployed_at` are available. Plan corrected from the original wording.
- **Hooks (`hooks.ts:45`):** add `"starting"` to `TRANSITIONAL_STATUSES` so `usePods` + `usePod` keep polling past apply-ack until truly `running`. Keep the 2s/2min poll bounds — `.4`'s reconciler runs every minute, so 2 min covers one full reconcile cycle plus margin.
- **`PodStatusBadge.tsx`:** `starting` → `primary` variant (matches `deploying`; both are "in-progress"), label `"Starting"`. Currently the `statusVariant`/`statusLabel` maps have no `starting` key, so a `:starting` pod renders `undefined` and crashes.
- **`PodActions.tsx`:** add an explicit `case "starting": return []` to `getAvailableActions` (same as `deploying` — no destructive mid-transition actions). Currently falls through to `default: []`, which works but is implicit.
- **`[id].tsx:78`:** add `"starting"` to the local `TRANSITIONAL_STATUSES` so the "Polling for status updates…" indicator stays visible. Surface `deployed_at` in the Timeline section alongside created/updated.
- **Polling UX:** keep the "Polling for status updates…" indicator (`[id].tsx:179-181`) active during `starting`.

## Scope Boundaries

**In scope:** types regen + hooks/polling + badge/detail/actions UI + tests.
**Out of scope:** redesigning the pod detail layout (that's `fluxvale-oge`); live log streaming.

## References

- Parent: `fluxvale-ozu`; deps: `fluxvale-ozu.3`, `fluxvale-ozu.4`
- `apps/web/src/api/hooks.ts`, `apps/web/src/api/pod-types.ts`
- `apps/web/src/features/pods/components/{PodStatusBadge,PodActions,PodCard}.tsx`, `apps/web/src/pages/pods/[id].tsx`

## Validation

- `npm run ci` (lint + format + typecheck + test + build) passes.
- `types-staleness` CI check passes (committed `types.ts` matches a clean rebuild).
- Manual: create+deploy a pod, watch the badge progress pending → deploying → starting → running with continued polling, and error states render clearly.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #298 — https://github.com/fluxvale/fluxvale/pull/298
- **Outcome:** Wired the `:starting` pod status through the frontend (types, polling, badge, actions, timeline); pods now poll until truly running and the badge no longer crashes on `:starting`.
