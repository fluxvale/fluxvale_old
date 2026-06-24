## Goal

Create RBAC resources so the platform ServiceAccount can manage K8s resources across `app-*` namespaces, and enable Traefik cross-namespace TLS secret references so IngressRoutes in app namespaces can use the wildcard cert from the `platform` namespace.

## Context

This is child 1 of the "Enable platform K8s deployment pipeline" epic (fluxvale-j24). It addresses two of the three blockers: missing RBAC and cross-namespace cert access.

The platform API runs as a pod in `fluxvale-staging` (or `fluxvale-production`) namespace. When a user creates and deploys a pod, the platform needs to create a namespace (`app-<id>`), then create Deployment, Service, IngressRoute, PVC, and Secret resources inside that namespace. Currently, the platform SA has zero permissions outside its own namespace.

The wildcard TLS certs (`wildcard-fluxvale-app-tls`, `wildcard-staging-fluxvale-app-tls`) live in the `platform` namespace. Traefik IngressRoutes created in `app-<id>` namespaces need to reference these certs. By default, Traefik only resolves secrets in the same namespace as the IngressRoute.

## Decisions

- **ClusterRole + ClusterRoleBinding** (not Role/RoleBinding) — the platform creates arbitrary `app-*` namespaces dynamically, so cluster-scoped permissions are needed for namespace creation. Resource-scoped permissions (deployments, services, etc.) will be granted cluster-wide but limited to `app-*` namespaces via resource name prefixes where possible.
- **Traefik cross-namespace:** Enable `allowCrossNamespace: true` for both `kubernetesIngress` and `kubernetescrd` providers in Traefik Helm values. Update the ingress module to append `@platform` to the TLS secret name.
- **Security consideration:** `allowCrossNamespace` is global, but since only the platform SA creates IngressRoutes (users don't have direct K8s access), the risk is nil.

## Scope

**In scope:**
- ClusterRole with permissions: namespaces (create/get/delete), deployments, services, persistentvolumeclaims, secrets, ingressroutes (traefik.io CRD), ingresses
- ClusterRoleBinding binding ClusterRole to platform SA
- Traefik Helm values: add `allowCrossNamespace` flags
- Ingress module code: append `@<cert-namespace>` to TLS secret name reference

**Out of scope:**
- Enabling K8s client (child .2)
- Setting cluster domain (child .2)
- E2E validation (child .3)

## References

- Parent epic: fluxvale-j24
- Pod deploy flow: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex
- Ingress builder: apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex
- Platform deployment: infra/flux/base/apps/platform-deployment.yaml
- Traefik Helm values: infra/helm/traefik/

## Validation

- ClusterRole/ClusterRoleBinding apply successfully
- `kubectl auth can-i create namespaces --as=system:serviceaccount:fluxvale-staging:default` returns yes
- Traefik picks up `allowCrossNamespace` config without errors
- Ingress module produces IngressRoute specs with `@platform` suffix on TLS secret name
- Platform tests pass with coverage maintained

## Completion

- **Status:** Implemented — ready for review
- **Claimed at:** 2026-06-24

### Implemented Changes

1. **RBAC (infra/flux/):**
   - `ServiceAccount/fluxvale-platform` in base apps (created in both staging + production namespaces via overlay)
   - `ClusterRole/fluxvale-platform-deployer` — namespaces, deployments, services, PVCs, secrets, IngressRoutes (CRUD)
   - `ClusterRoleBinding` for staging + production SAs
   - Platform deployment updated with `serviceAccountName: fluxvale-platform`

2. **Traefik cross-namespace (infra/helm/traefik/values-baremetal.yaml):**
   - `allowCrossNamespace: true` for both `kubernetesIngress` and `kubernetesCRD` providers

3. **Ingress module (apps/platform/):**
   - `ingress.ex`: new `cert_namespace` spec field; appends `@<namespace>` to TLS secret name for Traefik cross-namespace references
   - `pod.ex`: `ingress_spec/2` passes `cert_namespace: "platform"` when TLS is enabled

4. **Tests:**
   - New test: "appends @namespace when cert_namespace is provided"
   - Updated production + staging pod deploy tests to assert `cert_namespace: "platform"`
   - 384 tests pass, 94.4% coverage, lint clean
