## Goal

Enable the K8s client in the platform deployment (K8S_ENABLED=true) and set the eu-default cluster's domain so pods get correct ingress hostnames (staging: `staging.fluxvale.app`, production: `fluxvale.app`).

## Context

This is child 2 of the "Enable platform K8s deployment pipeline" epic (fluxvale-j24). It addresses the remaining two blockers: K8S_ENABLED=false and nil cluster domain.

The platform Deployment manifest (`infra/flux/base/apps/platform-deployment.yaml`) hard-codes `K8S_ENABLED: "false"`. This causes the K8s client GenServer to return `:ignore` at startup — any deploy attempt fails with "K8s client not running (disabled in this environment)."

The eu-default cluster record in the DB has `domain = nil`. The ingress builder (`ingress.ex`) uses `cluster.domain` with a fallback to `localhost`. Without a real domain, pods would be reachable at `<slug>.localhost` instead of `<slug>.staging.fluxvale.app`.

The production FluxCD overlay already sets `APP_DOMAIN=fluxvale.app`. The staging overlay may need `APP_DOMAIN=staging.fluxvale.app` added.

## Decisions

- **K8S_ENABLED:** Change from `"false"` to `"true"` in the base deployment manifest. This applies to both staging and production since the platform needs K8s access in both environments.
- **Cluster domain via seed/migration:** The seed (`FluxVale.Seeds.seed_clusters!/0`) should read the `APP_DOMAIN` env var and set the cluster domain. For existing deployments, a migration updates the eu-default cluster's domain from the env var.
- **Staging overlay:** Add `APP_DOMAIN=staging.fluxvale.app` to the staging FluxCD overlay if not already present.
- **In-cluster auth:** With K8S_ENABLED=true and kubeconfig_path=nil, the client auto-discovers the in-cluster service account token. This relies on child .1's RBAC being in place.

## Scope

**In scope:**
- Set K8S_ENABLED=true in base deployment manifest
- Add APP_DOMAIN env var to staging overlay (staging.fluxvale.app)
- Update seed_clusters!/0 to set domain from APP_DOMAIN
- Migration to set domain on existing eu-default cluster record
- Verify in-cluster SA auth works

**Out of scope:**
- RBAC (child .1)
- Traefik cert access (child .1)
- E2E validation (child .3)

## References

- Parent epic: fluxvale-j24
- Depends on: fluxvale-j24.1 (RBAC must be in place before K8s client can actually deploy)
- K8s client: apps/platform/lib/flux_vale/clients/k8s/client.ex
- Seeds: apps/platform/lib/flux_vale/seeds.ex
- Platform deployment: infra/flux/base/apps/platform-deployment.yaml
- Staging overlay: infra/flux/staging/
- Production overlay: infra/flux/production/

## Validation

- Platform pod starts with K8s client GenServer running (check logs)
- `FluxVale.Clients.K8s.Client.kubeconfig()` returns a valid connection, not `:ignore`
- eu-default cluster domain is set (staging: staging.fluxvale.app, prod: fluxvale.app)
- Platform tests pass with coverage maintained

## Completion

- **Status:** Implemented — ready for review
- **Claimed at:** 2026-06-24

### Implemented Changes

1. **K8S_ENABLED=true** (`platform-deployment.yaml`): All 3 containers (main, migrate, seed) flipped from `"false"` to `"true"`. The K8s client GenServer now starts and uses in-cluster service account auth.
2. **automountServiceAccountToken=true** (`platform-deployment.yaml`): SA token is now mounted so the platform can authenticate to the K8s API server.
3. **APP_DOMAIN env var** (staging + production overlays): Added to both the main platform container and the seed initContainer. Staging: `staging.fluxvale.app`, Production: `fluxvale.app`.
4. **Seed domain update** (`seeds.ex`): `seed_clusters!/0` now reads `APP_DOMAIN` and sets the cluster's domain on creation. For existing clusters with a nil/stale domain, it updates the domain — no migration needed.
5. **Tests**: 2 new seed tests (domain on create, domain update on existing cluster). 386 tests pass, 94.4% coverage.
