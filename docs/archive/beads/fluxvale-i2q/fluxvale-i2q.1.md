# beads Task: i2q.1 — Wildcard Certificate Rollout to App Namespaces

## Goal

Make the wildcard TLS certificates available in every app namespace so that pod IngressRoutes can reference them directly instead of requesting new certs per subdomain. Covers both `*.fluxvale.app` (production) and `*.staging.fluxvale.app` (staging).

## Context

The production wildcard cert (`wildcard-fluxvale-app-tls`) was issued by cert-manager into the `platform` namespace during `fluxvale-m71.13`. A staging wildcard cert (`wildcard-staging-fluxvale-app-tls` for `*.staging.fluxvale.app`) does not yet exist and must be created — the existing `*.fluxvale.app` cert does NOT cover two-level-deep subdomains like `<slug>.staging.fluxvale.app`.

App namespaces (e.g., `app-a1b2c3d4`) cannot access secrets from other namespaces. This means every pod's IngressRoute currently has two bad options:
1. Use `certResolver: letsencrypt` — requests a new cert for every subdomain (rate limit risk, slow). **Also a bug:** the name `letsencrypt` matches no deployed ClusterIssuer (they're `letsencrypt-production`/`letsencrypt-staging`).
2. Reference a non-existent secret — TLS fails

This task fixes the foundation so that all subsequent ingress tasks (i2q.2–i2q.6) work efficiently.

## Decisions

- **Two wildcard certs**: Production uses `wildcard-fluxvale-app-tls` (`*.fluxvale.app`); staging uses `wildcard-staging-fluxvale-app-tls` (`*.staging.fluxvale.app`). The staging cert is a new `Certificate` CRD mirroring the production one (`certificate-staging.yaml`), using the same Cloudflare DNS-01 ClusterIssuer.
- **Secret replication via Reflector (IaC, not application code)**: Deploy the [Reflector](https://github.com/emmanuel-keller/reflector) Helm operator. It auto-replicates annotated K8s secrets across namespaces. Annotate the wildcard cert secrets (`reflector.v1.mittwald.de/reflects: "true"`) so they auto-copy from `platform` into `fluxvale-staging` / `fluxvale-production` namespaces. No `Kubereq.apply` calls in the deployer.
- **Why Reflector, not fnox or manual copy**: fnox handles *static* secrets from Bitwarden (API tokens, DB URLs). TLS certs are *dynamic* — issued by cert-manager at runtime, rotating periodically. They can't be stored in Bitwarden. The existing manual duplication pattern (same secret declared multiple times in fnox/kubectl) is fragile and doesn't work for dynamic certs. Reflector is the standard IaC-native solution for this.
- **Why not TLSStore / defaultCertificate?** Traefik's `TLSStore` requires `allowCrossNamespace` config and cluster-wide changes. Reflector is simpler and more explicit — each namespace gets its own copy of the secret.
- **Ingress module update**: Add `tls_secret_name` to `Ingress.create` spec type and `build_manifest/3`. When `tls_secret_name` is present and `tls: true`, emit `tls: %{"secretName" => tls_secret_name}` instead of `tls: %{"certResolver" => cert_resolver}`. When absent, falls back to existing `certResolver` behavior (backward compatible).
- **Environment-aware secret mapping**: `:production` → `wildcard-fluxvale-app-tls`, `:staging` → `wildcard-staging-fluxvale-app-tls`, `:local` → no-op (kind uses HTTP, no TLS).
- **Scope boundary with i2q.2**: This task makes `ingress_spec/2` pass `tls_secret_name` for production. It does NOT change the staging domain (still `localhost`) or enable TLS for staging — that's i2q.2. The staging cert + Reflector will already be in place when i2q.2 flips the switch.
- **Local dev**: In kind, keep using HTTP (`web` entrypoint, no TLS). Wildcard certs only matter for staging/production.

## Implementation Plan

### Infra changes (`infra/`)

| File | Change |
|------|--------|
| `helm/reflector/values-baremetal.yaml` | **NEW** — Helm values for Reflector operator. |
| `ansible/roles/reflector/tasks/main.yml` | **NEW** — Helm install role (repo add → upgrade --install → wait). Mirrors `cert_manager` role pattern. |
| `ansible/roles/reflector/defaults/main.yml` | **NEW** — chart version, namespace, values path. |
| `ansible/playbooks/bootstrap.yml` | Add `reflector` role after `cert_manager`, before `cert_manager_issuers`. |
| `kubernetes/cert-manager/certificate-production.yaml` | Add Reflector annotations for auto-replication. |
| `kubernetes/cert-manager/certificate-staging.yaml` | **NEW** — staging wildcard cert CRD for `*.staging.fluxvale.app`, with Reflector annotations. |
| `ansible/roles/cert_manager_issuers/tasks/main.yml` | Add apply + wait-for-Ready + verify-secret block for staging cert. |

### Backend changes (`apps/platform/`)

| File | Change |
|------|--------|
| `lib/flux_vale/clients/k8s/resources/ingress.ex` | Add `tls_secret_name` to `@type spec` and `build_manifest/3`. When present → `tls.secretName`; else → `tls.certResolver`. |
| `lib/flux_vale/domains/infrastructure/resources/pod.ex` | Update `ingress_spec/2` to pass `tls_secret_name` for production. |
| `test/flux_vale/clients/k8s/resources/ingress_test.exs` | Add test: `tls_secret_name` present → `tls.secretName` emitted, `certResolver` absent. |
| `test/flux_vale/domains/infrastructure/pod_test.exs` | Update deploy test: verify `tls_secret_name` is passed in ingress spec. |

## References

- Parent epic: `fluxvale-i2q`
- Precedes: `fluxvale-i2q.2` (staging subdomain assignment)
- Wildcard cert: `docs/beads/fluxvale-m71/fluxvale-m71.13.md`
- Ingress module: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex`
- K8s Secret API: Use `Kubereq` with `api_version: "v1"`, `kind: "Secret"`

## Validation

- [ ] Staging `Certificate` CRD for `*.staging.fluxvale.app` exists and is Ready
- [ ] After deploying a pod, `kubectl get secret -n app-<id>` shows the correct wildcard cert (`wildcard-fluxvale-app-tls` for prod, `wildcard-staging-fluxvale-app-tls` for staging)
- [ ] IngressRoute for the pod references the correct `secretName`
- [ ] No new Certificate resources are created for pod subdomains
- [ ] `curl -v https://<subdomain>.fluxvale.app` uses the wildcard cert (verify with `openssl s_client`)
- [ ] Local dev still works without TLS (no changes to kind behavior)
- [ ] Tests pass with coverage maintained

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-06-22
- **Closed at:**
- **Merged via:**
- **Outcome:**
