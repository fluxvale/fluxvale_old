# beads Task: hda — Task i2q.6: Wildcard Certificate Rollout to App Namespaces

## Goal

Make the `*.fluxvale.app` wildcard TLS certificate available in every app namespace so that pod IngressRoutes can reference it directly instead of requesting new certs per subdomain.

## Context

The wildcard cert (`wildcard-fluxvale-app-tls`) was issued by cert-manager into the `platform` namespace during `fluxvale-m71.13`. However, app namespaces (e.g., `app-a1b2c3d4`) cannot access secrets from other namespaces. This means every pod's IngressRoute currently has two bad options:
1. Use `certResolver: letsencrypt` — requests a new cert for every subdomain (rate limit risk, slow)
2. Reference a non-existent secret — TLS fails

This task fixes the foundation so that all subsequent ingress tasks (i2q.1–i2q.5) work efficiently.

## Decisions

- **Copy-on-deploy strategy**: When the deployer creates an app namespace, it also copies the `wildcard-fluxvale-app-tls` secret from `platform` into that namespace.
- **Why not TLSStore / defaultCertificate?** Traefik's `TLSStore` requires cluster-wide configuration changes and doesn't work well with namespace-scoped IngressRoutes. Copying the secret is simpler and more explicit.
- **Secret copy mechanism**: Use `Kubereq` to read the secret from `platform`, then create it in the app namespace with the same data. This is a one-time copy per namespace, not per pod.
- **Ingress module update**: Add `tls_secret_name` option to the `Ingress.create` spec. When provided, the IngressRoute uses `tls.secretName` instead of `tls.certResolver`.
- **Production only**: In local dev (kind), keep using HTTP (`web` entrypoint, no TLS). The wildcard cert only matters for staging/production.

## References

- Parent epic: `fluxvale-i2q`
- Precedes: `fluxvale-mda` (staging subdomain assignment)
- Wildcard cert: `docs/beads/fluxvale-m71/fluxvale-m71.13.md`
- Ingress module: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex`
- K8s Secret API: Use `Kubereq` with `api_version: "v1"`, `kind: "Secret"`

## Validation

- [ ] After deploying a pod, `kubectl get secret -n app-<id>` shows `wildcard-fluxvale-app-tls`
- [ ] IngressRoute for the pod references `secretName: wildcard-fluxvale-app-tls`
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
