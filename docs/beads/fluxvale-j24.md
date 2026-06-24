# beads Epic: j24 — Enable platform K8s deployment pipeline

## Goal

Make the platform API capable of actually deploying pods to the K8s cluster by fixing three blockers discovered during q6q E2E validation: missing RBAC, K8S_ENABLED=false, and nil cluster domain.

## Context

After merging the create pod rework (epic q6q), E2E validation against staging revealed that the platform cannot deploy pods. The code is correct (CI passes, unit tests pass), but the infrastructure is not configured to allow it.

The platform API runs in the `fluxvale-staging` namespace on the Nuremberg k3s server (159.195.151.119). When a user creates and deploys a pod, the platform needs to:
1. Create a namespace (`app-<id>`)
2. Create Deployment, Service, IngressRoute, PVC, Secret resources inside that namespace
3. Have the IngressRoute reference the wildcard TLS cert for `*.staging.fluxvale.app`

Three blockers prevent this:
1. **K8S_ENABLED=false** — the K8s client GenServer never starts
2. **No RBAC** — the platform SA has no permissions outside its own namespace
3. **Cluster domain is nil** — ingress hostnames fall back to `localhost`

Additionally, the wildcard TLS cert lives in the `platform` namespace but IngressRoutes are created in `app-<id>` namespaces, requiring cross-namespace secret references.

## Decisions

- **TLS cert access:** Traefik cross-namespace secret references (Option B). Enable `allowCrossNamespace` in Traefik Helm values, reference cert as `wildcard-<domain>-tls@platform` in IngressRoutes. Always current (cert-manager renews in place), no per-deploy copy, standard Traefik multi-namespace pattern.
- **RBAC scope:** ClusterRole + ClusterRoleBinding (not Role/RoleBinding) because the platform dynamically creates arbitrary `app-*` namespaces.
- **K8S_ENABLED:** Change to `true` in the base deployment manifest — applies to both staging and production.
- **Cluster domain:** staging uses `staging.fluxvale.app`, production uses `fluxvale.app`. Set via seed reading `APP_DOMAIN` env var, with a migration for existing deployments.
- **Staging and production are namespaces on the same physical k3s server** (Nuremberg). RBAC changes apply cluster-wide.

## Sub-task Breakdown

| Issue | Task | Priority | Layer | Depends on |
|------|------|----------|-------|------------|
| fluxvale-j24.1 | RBAC + Traefik cross-namespace cert access | P0 | infra + platform | — |
| fluxvale-j24.2 | Enable K8s client + set cluster domain | P0 | infra + platform | — |
| fluxvale-j24.3 | Staging E2E validation | P1 | validation | .1, .2 |

### Dependency Graph

```
  .1 (RBAC + cert)     .2 (K8s client + domain)
         \                    /
          \                  /
           →  .3 (E2E)  ←
```

## Scope

**In scope:**
- ClusterRole + ClusterRoleBinding for platform SA
- Traefik allowCrossNamespace flag + ingress module cert reference update
- K8S_ENABLED=true in FluxCD manifests
- Cluster domain set via seed/migration
- Staging E2E validation of the full create → deploy → running flow

**Out of scope:**
- Custom domains (i2q.4-i2q.6)
- Production E2E validation (i2q.3)
- Multi-cluster support

## References

- Preceded by: q6q (create pod rework — code-complete but not E2E validated)
- Enables: i2q.3 (production subdomain E2E validation)
- Server: nuremberg-01 (159.195.151.119), k3s, SSH-only access
- Pod deploy flow: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex
- K8s client: apps/platform/lib/flux_vale/clients/k8s/client.ex
- Ingress builder: apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex
- Platform deployment: infra/flux/base/apps/platform-deployment.yaml
- Traefik Helm values: infra/helm/traefik/
- Seeds: apps/platform/lib/flux_vale/seeds.ex
- Wildcard certs: `wildcard-fluxvale-app-tls`, `wildcard-staging-fluxvale-app-tls` (both in `platform` namespace, both Ready)

## Validation

The epic is complete when:
- [ ] A pod created via the API with `app_version_id` + `region: "eu"` deploys successfully
- [ ] The pod reaches `status: "running"` in K8s
- [ ] `curl https://<slug>.staging.fluxvale.app` returns HTTP 200 with valid TLS
- [ ] The test pod is destroyed after verification
- [ ] All platform tests pass with coverage maintained

## Completion

- **Status:** Planning
- **Started at:** 2026-06-24
- **Sub-tasks:** 0/3 complete
