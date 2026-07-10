# fluxvale-ozu.1 — Add health probes to customer pod manifests

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Enabler · **Deps:** —

## Goal

Add `readinessProbe` and `startupProbe` (optionally `livenessProbe`) to the customer-pod Deployment manifest so Kubernetes's notion of "ready" means "the app is actually serving requests," not merely "the container process started."

## Context

Enabler for the Pod Readiness epic. Today `build_manifest` (`deployment.ex:318-410`) emits `containerPort`, `resources`, `env`, `volumeMounts` — but no probes. Without probes, even after the reconciler (`.4`) reads `Deployment.status`, K8s reports "ready" the instant the process starts, before it can accept traffic. Probes are the foundational signal the whole epic depends on.

## Decisions

- **Probe types:** `readinessProbe` + `startupProbe`. No `livenessProbe` (risk: killing a slow-to-start app; K8s will restart crash-looping pods regardless).
- **Mechanism:** HTTP GET on the pod's configured `port` at path `/`.
- **readinessProbe thresholds:** `periodSeconds: 5`, `failureThreshold: 3`, `initialDelaySeconds: 0` (startupProbe gates initial readiness, so no initial delay needed).
- **startupProbe thresholds:** `periodSeconds: 5`, `failureThreshold: 18` (= 90s max before K8s kills and restarts; generous for long image pulls / DB migrations).
- **Port source:** reuse the pod `port` attribute already in the manifest.
- **Backward compat:** existing pods get the default probe; no schema break.
- **No probe on SFTPGo sidecar:** the sidecar's readiness is not tracked; probes apply to the app container only.

## Scope Boundaries

**In scope:** manifest builder changes + tests.
**Out of scope:** per-app probe overrides from the catalog (follow-up); gRPC/TCP-only probe variants; changing the `status` flip (that's `.4`).

## References

- Parent: `fluxvale-ozu`
- `apps/platform/lib/flux_vale/clients/k8s/resources/deployment.ex`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`

## Validation

- `mix test test/flux_vale/clients/k8s/resources/deployment_test.exs` — 38 tests, 0 failures.
- Probe assertions in `create/4 minimal spec` test + dedicated `create/4 health probes` describe block (4 tests).
- `MIX_ENV=test mix coveralls.json` — 571 tests, 0 failures; deployment.ex at 94.7%.
- `mix lint.ci` (credo) — clean.
- This task does **not** change the current `:running` flip — only the emitted manifest.

## Completion

- **Status:** Closed
- **Closed at:** 2026-07-10
- **Merged via:** PR #275 — https://github.com/fluxvale/fluxvale/pull/275
- **Outcome:** Added readinessProbe + startupProbe to app container in Deployment manifest builder. Probes use HTTP GET on pod's port at `/`, with generous startupProbe failureThreshold (18 = 90s) for slow image pulls/migrations. No livenessProbe, no probes on SFTPGo sidecar. Locked in ozu.4 readiness-model decision (option A: new `:starting` state).
