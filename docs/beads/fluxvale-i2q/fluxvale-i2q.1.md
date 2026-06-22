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
- **Copy-on-deploy strategy**: When the deployer creates an app namespace, it copies the appropriate wildcard secret from `platform` into that namespace (based on cluster environment).
- **Why not TLSStore / defaultCertificate?** Traefik's `TLSStore` requires cluster-wide configuration changes and doesn't work well with namespace-scoped IngressRoutes. Copying the secret is simpler and more explicit.
- **Secret copy mechanism**: Use `Kubereq` to read the secret from `platform`, then create it in the app namespace with the same data. This is a one-time copy per namespace, not per pod.
- **Ingress module update**: Add `tls_secret_name` option to the `Ingress.create` spec. When provided, the IngressRoute uses `tls.secretName` instead of `tls.certResolver`.
- **Local dev**: In kind, keep using HTTP (`web` entrypoint, no TLS). Wildcard certs only matter for staging/production.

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

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
