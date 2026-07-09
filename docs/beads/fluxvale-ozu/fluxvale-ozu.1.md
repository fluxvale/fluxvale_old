# fluxvale-ozu.1 — Add health probes to customer pod manifests

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Enabler · **Deps:** —

## Goal

Add `readinessProbe` and `startupProbe` (optionally `livenessProbe`) to the customer-pod Deployment manifest so Kubernetes's notion of "ready" means "the app is actually serving requests," not merely "the container process started."

## Context

Enabler for the Pod Readiness epic. Today `build_manifest` (`deployment.ex:318-410`) emits `containerPort`, `resources`, `env`, `volumeMounts` — but no probes. Without probes, even after the reconciler (`.4`) reads `Deployment.status`, K8s reports "ready" the instant the process starts, before it can accept traffic. Probes are the foundational signal the whole epic depends on.

## Decisions

- **Probe types:** `readinessProbe` + `startupProbe` as core; `livenessProbe` only if cheap/safe (risk: killing a slow-to-start app). Default to readiness+startup.
- **Mechanism:** HTTP GET on the pod's configured `port` at a default path (`/` or `/health`); configurable if cheap.
- **Thresholds:** defaults that tolerate slow image pulls without false-failing fast apps; `startupProbe` gets a generous `failureThreshold` for long pulls/migrations.
- **Port source:** reuse the pod `port` attribute already in the manifest.
- **Backward compat:** existing pods get the default probe; no schema break.

## Scope Boundaries

**In scope:** manifest builder changes + tests.
**Out of scope:** per-app probe overrides from the catalog (follow-up); gRPC/TCP-only probe variants; changing the `status` flip (that's `.4`).

## References

- Parent: `fluxvale-ozu`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`

## Validation

- `mix test` (extend manifest-builder tests to assert probe specs present).
- Manual: deploy sample app, `kubectl describe deployment` shows probes, pod reaches `Ready` only once endpoint responds.
- This task does **not** change the current `:running` flip — only the emitted manifest.

## Completion

_(filled on merge)_
