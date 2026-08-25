# Epic: fluxvale-ozu — Pod Readiness Tracking

**Priority:** P1
**Type:** epic
**Status:** open

## Goal

A Pod must only be shown to users as running when it is actually ready and serving traffic. Today the Pod's `status` flips to `:running` the moment the Kubernetes API **acknowledges** the Deployment manifest (`pod.ex:221`, inside the deploy `after_action` hook) — before the container image is pulled, scheduled, or listening. Users see a green "Running" badge and the frontend stops polling (`hooks.ts:40,127-134`) while the subdomain still 502s, and a crash-looping pod stays `:running` forever because nothing reconciles DB status against real cluster state.

## Context

Investigation (session 2026-07-09) found the following gaps:

- **Optimistic `:running` on K8s apply-ack** — `pod.ex:221` flips status right after `Deployment.create` returns (HTTP 200/201 from `Kubereq.apply`), not after the container is ready.
- **No probes on customer pods** — `deployment.ex` `build_manifest` (`deployment.ex:318-410`) emits no `readinessProbe`/`startupProbe`, so even K8s considers the pod "ready" the instant the process starts.
- **No reconciler** — no background process refreshes DB status from the cluster; the only writer of `:running` is the deploy/start `after_action` hooks. Crash-looping pods stay `:running` forever.
- **Synchronous deploy** — the K8s orchestration runs inline in the HTTP request (`pod.ex:201-231`), so the `:deploying` window is invisible to the frontend's 2s poll.
- **Dead helpers** — `Deployment.wait_for_ready` (`deployment.ex:266-306`) and `PersistentVolumeClaim.wait_for_bound` (`persistent_volume_claim.ex:153`) exist but are never called.
- **Job-queue design exists** — `.agent_notes/docs/04_job_queue.md` nominates Oban as the intended direction.

## Decisions

- **Approach:** full fix — probes + Oban + reconciler (chosen over a minimal "wire `wait_for_ready`" patch that would block the request and not catch post-deploy failures).
- **Readiness modeling:** deferred to `.4` planning — either a new `:starting` status state or a separate `ready` boolean field. Default leans toward a new state to keep the enum the single source of truth.
- **Reconciler transport:** Oban cron (consistent with the existing job-queue design doc).
- **No supersession:** no existing ticket covers pod-provisioning completeness; closest epic `fluxvale-oge` is unrelated (UX features: log viewer, backups, cost calculator).

## Scope

**In scope:** health probes on customer pod manifests; Oban job queue; deploy/start moved off the synchronous request into a background job; a reconciler that reflects real cluster state into Pod status; richer readiness surfaced through the API and UI; cleanup of dead helpers.

**Out of scope:** autoscaling/horizontal scaling; log streaming (separate epic `fluxvale-oge`); metrics/alerting (separate epic `fluxvale-5yx`); billing-gate interaction (`fluxvale-bzf.5`); multi-replica rollout strategies (canary/blue-green).

## Sub-task Breakdown

| Issue | Task | Phase | Deps |
|------|------|-------|------|
| `fluxvale-ozu.1` | Add health probes to customer pod manifests | Enabler | — |
| `fluxvale-ozu.2` | Add Oban job queue infrastructure | Enabler | — |
| `fluxvale-ozu.3` | Migrate pod deploy to a background Oban job | Body | `.2` |
| `fluxvale-ozu.4` | Add pod status reconciler | Body | `.1`, `.2` |
| `fluxvale-ozu.5` | Surface real readiness to the UI | Body | `.3`, `.4` |
| `fluxvale-ozu.6` | Closeout: E2E verification & cleanup | Closeout | `.3`, `.4`, `.5` |

## Dependency Graph

```
 .1 (probes) ─────┐
                  ├──▶ .4 (reconciler) ──┐
 .2 (Oban) ──┬──▶ .3 (deploy job) ──┐    ├──▶ .5 (UI) ──▶ .6 (closeout)
             └─────────────────────┴─────┘
```

- `.1`, `.2` are enablers (no deps, parallelizable).
- `.3` needs `.2`; `.4` needs `.1` + `.2`; these two body tasks can proceed in parallel once enablers land.
- `.5` needs both `.3` and `.4`.
- `.6` (closeout) depends on all body tasks.

## Validation

Each child carries its own validation (see child docs). Epic-level acceptance: a Pod created → deployed on staging transitions through the documented states and only shows "Running" when its replicas are actually ready; a crash-looping image surfaces as an error state automatically.

## References

- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (deploy action, status flips)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/status.ex` (status enum)
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex` (`build_manifest`, `wait_for_ready`, `status`)
- `apps/web/src/api/hooks.ts` (polling), `apps/web/src/features/pods/components/PodStatusBadge.tsx`
- `.agent_notes/docs/04_job_queue.md` (job queue design)

## Completion

- **Planning PR:** #272 — https://github.com/fluxvale/fluxvale/pull/272 (this epic's planning docs; PM-only)
- _(child merges recorded here as they land)_
