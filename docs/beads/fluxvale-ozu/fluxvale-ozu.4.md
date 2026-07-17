# fluxvale-ozu.4 — Add pod status reconciler

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Body · **Deps:** `fluxvale-ozu.1`, `fluxvale-ozu.2`

## Goal

Add a reconciler that periodically reads real Deployment status from the cluster and corrects the Pod's DB `status`, so a Pod only reads as `:running` when its replicas are actually ready — and flips to `:error` when it's crash-looping or failing. This closes the core correctness gap of the epic.

## Context

Body task; depends on `.1` (probes, so "ready" means "serving") and `.2` (Oban infra). Today nothing reconciles DB status against the cluster — the only writer of `:running` is the deploy/start hooks. With `.3`, deploy flips to `:running` on K8s apply-ack; this task inserts a state between apply-ack and real readiness and keeps DB status honest thereafter. `Deployment.status/4` (`deployment.ex:160-183`) already computes `ready`/`available`/`conditions` from the live cluster — but it's never persisted or used.

## Decisions

- **Readiness model (decided — A):** a new status state `:starting` inserted between `:deploying` and `:running`. The deploy job lands the pod in `:starting`; the reconciler flips it to `:running` once `readyReplicas >= replicas`. Keeps the enum the single source of truth and the UI simple. (Decided by engineer 2026-07-10; option B — separate `ready` boolean — rejected.)
- **Reconciler transport (refined post-ozu.2):** an **AshOban scheduled trigger** `:reconcile_status` on the Pod resource — NOT a raw `Oban.Worker`. Rationale: AGENTS.md mandates AshOban for background work (ozu.2 was flagged off raw Oban for this reason), the `:reconciler` queue is already provisioned (`config.exs:70`), and the per-record trigger model gives per-pod retryability/observability that a sweeping worker lacks. The trigger is **scheduler-only** (`scheduler_cron "* * * * *"`, no `RunObanTrigger` change anywhere) — Oban's scheduler enqueues one job per pod matching the trigger's `where status in [:deploying, :starting, :running]`. Queue: `:reconciler`.
- **Cadence — ~1 minute, not 15-30s:** open-source Oban (`pro?: false`, `config.exs:34`) only supports minute-granularity cron. A ~1-min platform reconcile is acceptable because K8s probes (added in .1) run every 5s — the reconciler only mirrors the outcome, it doesn't gate container readiness. Original "15-30s" target is dropped as infeasible without Oban Pro.
- **Deploy + start both land in `:starting`:** `perform_k8s_deploy` (`pod.ex:541`) and the `start` action (`pod.ex:306`) both currently flip straight to `:running`. Both become `:starting`; the reconciler is the single writer of `:running`. Otherwise `start` would reintroduce the optimistic-`:running` bug the epic exists to fix.
- **Transition rules (final):** `pending → :deploying | :error`; `deploying → :starting | :error | :pending` (added `:pending` so `destroy_k8s` can reset an in-flight deploy); `starting → :running | :error`; `running → :stopped | :error | :pending`; `stopped → :starting | :error | :pending` (`:running` removed — `start` now routes through `:starting`); `error → :deploying | :starting | :pending` (added `:starting` for recovery). `:error` remains reachable from any state. The destroy/destroy_k8s guards now include `:starting` so a pod can be torn down from that state.
- **Stuck-`:deploying` backstop (promised in `pod.ex:43` moduledoc) — uses `deployed_at`, NOT `updated_at`:** the reconciler time-outs a pod whose `status == :deploying` AND `deployed_at` is older than a threshold (default 300s, configurable via `:deploy_stale_timeout_seconds`) → `:error`. `updated_at` is unsuitable because **every reconcile run bumps it** (Ash update_timestamp fires on the `:perform_reconcile` action's no-op write), so it can never measure deploy staleness. A new nullable `deployed_at` timestamp (set when the deploy action flips to `:deploying`) is the reliable signal. Migration `20260717010502_add_pod_deployed_at.exs` adds the column; the codegen-emitted `modify ... null: true` drift on `cluster_id`/`port`/`image` was stripped (per the AGENTS.md pods-drift rule).
- **Surfacing:** `:starting` rides the already-`public?` `status` attribute; `deployed_at` is `public? true`. Both regenerate `apps/web/src/api/types.ts` (scoped diff: `:starting` enum value + `deployed_at` field + filter schema, no non-JSON:API churn).
- **Dead-code cleanup (refined):** `Deployment.wait_for_ready` is **retained** as a K8s client utility — the `k8s_integration` tests use it to synchronize on real-cluster readiness, and the production pod-deploy path no longer calls it. Original plan was to delete it; kept because deleting would break the integration-test helpers. `PVC.wait_for_bound` evaluation deferred (out of scope).
- **`running → :starting` demotion dropped:** the original plan allowed the reconciler to demote `:running → :starting` on a transient readyReplicas drop. Dropped to avoid status churn — a `:running` pod only leaves `:running` on an explicit failure condition (`ReplicaFailure`/`ProgressDeadlineExceeded`) or `:stopped`/`:pending`. Transient blips self-heal on the next reconcile without a status flip.
- **Single PR:** the `:starting` state change and the reconciler must ship together — landing `:starting` without the reconciler regresses UX (pods stick in `:starting` forever). No clean seam to split.

## Scope Boundaries

**In scope:** AshOban reconciler trigger + action + change module; `:starting` status enum + transition-table changes; `deployed_at` field + migration; deploy/start land in `:starting`; destroy/destroy_k8s guards include `:starting`; `types.ts` regen; tests.
**Out of scope:** autoscaling; reconciling non-Deployment resources (Ingress/Service drift); multi-cluster fan-out beyond existing cluster lookup; UI consumption of `:starting` (that's `.5`).

## References

- Parent: `fluxvale-ozu`; deps: `fluxvale-ozu.1`, `fluxvale-ozu.2`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`:reconcile_status` trigger, `:perform_reconcile` action, `reconcile_k8s_status/1`)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/reconcile_status.ex` (new change module)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/status.ex`, `pod/status_transition.ex`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (`status/3`, `wait_for_ready/4` retained)

## Validation

- **Tests (594 → 598 passing, 0 failures):** `describe "status reconciler"` covers `:starting → :running` on ready, no-op while progressing, `:starting → :error` on ReplicaFailure / ProgressDeadlineExceeded / deployment-vanished / reason-only / bare-failure, `:running → :error` crash detection, idempotent no-op on healthy `:running`, no-op on transient K8s API error, no-op on kubeconfig-resolution failure, no-op on inactive states (`:pending`/`:stopped`/`:error`), stuck-`:deploying` timeout, fresh-`:deploying` left alone, and the `:perform_reconcile` action end-to-end. Existing transition tests updated to the new `deploying → starting → running` model.
- **Gates:** `mix compile --warnings-as-errors` ✅, `mix lint.ci` ✅, `mix dialyzer` ✅, `MIX_ENV=test mix coveralls.json` ✅.
- **Coverage:** Platform 96.12% (main 95.72%, delta +0.40%); patch check clean (no uncovered added lines). New code in `reconcile_status.ex` 100% covered; all new reconcile branches in `pod.ex` covered.
- **Types:** `types.ts` regenerated from a clean build; web `npm run typecheck` ✅.
- **Manual on staging (deferred):** deploy a slow/crashing image and watch status track real cluster state — operator validation, not a merge gate.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-17
- **Merged via:** PR #293 — https://github.com/fluxvale/fluxvale/pull/293
- **Outcome:** AshOban `:reconcile_status` trigger mirrors real Deployment readiness into Pod.status; new `:starting` state; reconciler is the single writer of `:running`; crash/stuck-deploy detection; `deployed_at` staleness signal. Unblocks ozu.5 (UI) and ozu.6 (closeout).
