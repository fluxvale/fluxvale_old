# fluxvale-ozu.5 — Surface real readiness to the UI

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Body · **Deps:** `fluxvale-ozu.3`, `fluxvale-ozu.4`

## Goal

Make the UI reflect real readiness: regenerate `types.ts` for any new status state/fields, poll until a Pod is truly ready, and surface starting/crash-loop states so users never see a green "Running" badge before the app can serve traffic.

## Context

Body task; depends on `.3` (so `:deploying` is observable) and `.4` (real readiness state/fields). Today the frontend polls only during transitional states `["pending","deploying"]` (`hooks.ts:40`) and stops the moment it sees `:running` — which `.4` makes honest, but the UI must treat the new `:starting` state as transitional and keep polling, plus render it and any conditions.

## Decisions

- **Types:** run `npm run generate-types` (offline, from compiled Ash resources) after a fresh `mix clean && mix compile` (per AGENTS.md staleness caveat). `types-staleness` CI must pass.
- **Hooks (`hooks.ts`):** add `:starting` (or the new readiness field) to the transitional poll set so polling continues past apply-ack until truly `:running`; keep or revisit the 2s/2min poll bounds.
- **`PodStatusBadge.tsx`:** add a variant for the new state (e.g. `:starting` → `primary`/spinner); `running` green, `error` danger.
- **Detail page (`[id].tsx`):** surface `available_replicas` / conditions / `status_message` during starting/error.
- **`PodActions.tsx`:** gate actions for the new state (likely no destructive mid-transition actions, same as `:deploying`).
- **Polling UX:** keep the "Polling for status updates…" indicator (`index.tsx:27-28`) active during the new transitional state.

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

_(filled on merge)_
