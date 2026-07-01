# beads Task: 08p.1 — Bruno staging collection

## Goal

A Bruno collection/env targeting staging that runs the full **create → deploy → verify → destroy** flow using PAT bearer auth.

## Context

Child 1 of the Bruno-against-staging epic (`fluxvale-08p`). This is where the epic's value lives: it exercises real K8s orchestration (namespace → PVC → secret → deployment → service → ingress → cert) end-to-end against staging — something the per-PR compose stack (`K8S_ENABLED=false`) cannot do. Depends on `fluxvale-vk7` (PAT auth) for headless authentication.

## Decisions

- **Auth:** PAT bearer token (`Authorization: Bearer <token>`), not dev-login/cookie. The token is supplied via `--env-var` / a staging env var, mirroring the per-PR suite's standalone-request pattern.
- **Flow:** `create-pod` (201, pending) → `deploy` (triggers K8s orchestration) → poll pod status until `running` → optionally curl the pod's subdomain to prove end-to-end Traefik routing → `destroy` (cleanup via destroy-k8s lifecycle).
- **Self-cleaning:** the `destroy` step is mandatory so each run leaves no K8s resources behind (cert-rate-limit and clutter discipline).
- **Env:** `bruno/environments/staging.bru` (`baseUrl` = staging URL). Auth/header details differ from the per-PR `ci.bru` (bearer token, no cookie).

## Scope Boundaries

- **In:** `staging.bru` env; the create→deploy→verify→destroy request sequence; status-polling.
- **Out:** The scheduled workflow itself (`08p.2`). Per-PR usage.

## References

- Parent: `fluxvale-08p`; depends on `fluxvale-vk7` (PAT auth)
- Builds on `bruno/` (per-PR suite, `fluxvale-64o.5`) — reuses its kebab-case / per-resource conventions
- Pod lifecycle: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (deploy = after_action K8s hooks)

## Validation

_To be completed during implementation._

## Completion

- **Status:** Planning
