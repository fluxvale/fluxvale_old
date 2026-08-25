# beads Task: wg2.1 — Deploy FlagSmith on K8s cluster

## Goal
Deploy FlagSmith as a self-hosted feature flag platform on the FluxVale Kubernetes cluster, dogfooding our app deployment pipeline.

## Context
Part of epic fluxvale-wg2 (Transition to trunk-based development with FlagSmith).

## Decisions

- **K8s manifests** (not Helm) — dogfoods our deployment pipeline
- **Separate PostgreSQL** — FlagSmith manages its own schema; separate DB for safety
- **Redis StatefulSet** — Required for FlagSmith caching
- **Ingress:** `flags.fluxvale.io` via existing Traefik + cert-manager
- **Storage:** PVC for FlagSmith file exports

## Components to Deploy

1. **PostgreSQL** (for FlagSmith)
   - StatefulSet or Deployment
   - PVC for data persistence
   - Service for internal access
   
2. **Redis**
   - Simple StatefulSet
   - Service for internal access
   
3. **FlagSmith API + UI**
   - Deployment with multiple replicas
   - Service for internal access
   - IngressRoute for external access
   - ConfigMap for environment variables
   - PVC for exports

## Validation

- [ ] FlagSmith UI accessible at `flags.fluxvale.io`
- [ ] FlagSmith API responds to health checks
- [ ] PostgreSQL connected and initialized
- [ ] Redis connected and caching
- [ ] TLS certificate valid
- [ ] All K8s resources in `Running` state

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** PR #
- **Outcome:** 
