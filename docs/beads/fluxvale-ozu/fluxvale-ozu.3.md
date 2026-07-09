# fluxvale-ozu.3 — Migrate pod deploy to a background Oban job

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Body · **Deps:** `fluxvale-ozu.2`

## Goal

Move the pod deploy (and start) K8s orchestration out of the synchronous HTTP request and into a background Oban worker, so the deploy action returns immediately after enqueueing and `:deploying` becomes a real, observable state the frontend can poll.

## Context

Body task; depends on `.2` (Oban infra). Today the entire K8s orchestration runs inline in the deploy action's `after_action` hook (`pod.ex:201-231`): Namespace → maybe PVC/Secret → Deployment → Service → Ingress → custom domains, then flips `:deploying → :running` (`pod.ex:221`). Because this blocks the single HTTP request, the 2s frontend poll rarely observes `:deploying`, and a slow image pull hangs the request. Moving it to a job makes `:deploying` genuine and unblocks `.5` (UI polling).

## Decisions

- **Enqueue-on-action:** `deploy`/`start` actions flip status to `:deploying` and enqueue an Oban job carrying the pod id; return immediately.
- **Worker:** an `Oban.Worker` performing the existing K8s calls — **reuse the existing resource modules verbatim**, do not rewrite them.
- **Status transitions in worker:** `:deploying → :running` on full K8s success; `:deploying → :error` with formatted `status_message` on failure (preserve error handling at `pod.ex:224,229`).
- **Does NOT gate `:running` on real readiness** — the worker still flips to `:running` on K8s apply-ack, same as today; true readiness-gating is `.4`. Keeping this a pure locality refactor improves reviewability. (Confirm during planning whether to fold in `.4`'s gating; default: separate.)
- **Concurrency:** prevent duplicate deploy jobs per pod (Oban `unique` on pod id + args).
- **`stop`/`destroy`/`destroy_k8s`:** out of scope unless trivially affected; leave synchronous.
- **Orphan sweep:** ensure a job that exhausts retries leaves the pod in `:error` (not stuck `:deploying`); consider a cron sweep for orphaned `:deploying` pods.

## Scope Boundaries

**In scope:** the `deploy`/`start` action refactor + worker + tests.
**Out of scope:** gating `:running` on real readiness (`.4`); rewriting K8s resource modules.

## References

- Parent: `fluxvale-ozu`; dep: `fluxvale-ozu.2`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`deploy`/`start` actions, `after_action` hook)
- `apps/platform/lib/flux_vale/clients/k8s/resources/*.ex`

## Validation

- Tests rewritten: (a) action enqueues a job, (b) job performs K8s calls and flips status. Oban test mode.
- `MIX_ENV=test mix coveralls.json` (no drop); `mix dialyzer`; `mix credo`.
- Manual: deploy a pod, observe `:deploying` is visible in the API/UI for a measurable window, then `:running`.

## Completion

_(filled on merge)_
