# fluxvale-ozu.4 — Add pod status reconciler

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Body · **Deps:** `fluxvale-ozu.1`, `fluxvale-ozu.2`

## Goal

Add a reconciler that periodically reads real Deployment status from the cluster and corrects the Pod's DB `status`, so a Pod only reads as `:running` when its replicas are actually ready — and flips to `:error` when it's crash-looping or failing. This closes the core correctness gap of the epic.

## Context

Body task; depends on `.1` (probes, so "ready" means "serving") and `.2` (Oban infra). Today nothing reconciles DB status against the cluster — the only writer of `:running` is the deploy/start hooks. With `.3`, deploy flips to `:running` on K8s apply-ack; this task inserts a state between apply-ack and real readiness and keeps DB status honest thereafter. `Deployment.status/4` (`deployment.ex:160-183`) already computes `ready`/`available`/`conditions` from the live cluster — but it's never persisted or used.

## Decisions

- **Readiness model (open fork — finalize here):**
  - **(A)** a new status state `:starting` inserted between `:deploying` and `:running`, where the deploy job lands the pod in `:starting` and the reconciler flips it to `:running` once `readyReplicas >= replicas`; or
  - **(B)** keep the 5-state enum and add a separate `ready` boolean + `available_replicas`/conditions fields.

  **Default: (A)** — keeps the enum the single source of truth and the UI simple. Confirm during planning.
- **Reconciler transport:** Oban cron job (every ~15-30s) iterating pods in `:deploying`/`:starting`/`:running`, calling `Deployment.status`, applying transitions via the existing `update_status` action + `StatusTransition` guard.
- **Transition rules:** `:starting → :running` when ready; `:starting/:running → :error` on crash-loop / failed conditions / sustained `readyReplicas == 0`; recover `:error → :starting` when the deployment recovers (idempotent).
- **Surfacing:** make any new state/fields `public? true` so they serialize to the API (drives `.5` types.ts regen). Update `pod/status.ex` and the transition table `pod/status_transition.ex`.
- **Dead-code cleanup candidate:** evaluate whether `Deployment.wait_for_ready` / `PVC.wait_for_bound` can finally be wired in or deleted (likely delete — the reconciler supersedes inline polling).

## Scope Boundaries

**In scope:** reconciler job + status enum/transition changes + serialization flags + tests.
**Out of scope:** autoscaling; reconciling non-Deployment resources (Ingress/Service drift); multi-cluster fan-out beyond existing cluster lookup.

## References

- Parent: `fluxvale-ozu`; deps: `fluxvale-ozu.1`, `fluxvale-ozu.2`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (`status`, `wait_for_ready`)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/status.ex`, `pod/status_transition.ex`

## Validation

- Tests: reconciler flips a mocked `Deployment.status` → correct DB transitions; idempotency on re-run; crash-loop → `:error`.
- `MIX_ENV=test mix coveralls.json`, `mix dialyzer`, `mix credo`.
- Manual on staging: deploy a slow/crashing image and watch status track real cluster state, not just apply-ack.

## Completion

_(filled on merge)_
