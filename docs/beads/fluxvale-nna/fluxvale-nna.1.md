# beads Task: nna.1 — Deploy Authentik Infrastructure on K8s

## Goal

Authentik running in the K8s cluster with PostgreSQL backend, Redis, and workers. Accessible via Traefik ingress at `id.fluxvale.com`.

## Context

This is the first task in the Authentik OIDC epic (`fluxvale-nna`). Authentik will serve as the centralized identity provider for all FluxVale services. Before any OIDC integration can happen, the infrastructure needs to be deployed and reachable.

The deployment goes into the existing K8s cluster alongside the platform services. Authentik needs ~2GB RAM minimum (server + worker + Redis).

## Decisions

- **Helm chart** for deployment — consistent with the rest of the platform (Traefik, cert-manager).
- **Same K8s cluster**, different namespace (e.g., `auth` or `identity`).
- **PostgreSQL**: reuse the existing platform database or provision a separate instance. Authentik needs its own database.
- **TLS**: cert-manager issues a dedicated certificate for `id.fluxvale.com` via DNS-01 challenge (reuse existing Cloudflare API token).
- **DNS**: Cloudflare A record `id.fluxvale.com` → Netcup server IP.

## Steps

1. Write Helm values for Authentik (server, worker, Redis)
2. Provision PostgreSQL database
3. Configure Traefik IngressRoute at `id.fluxvale.com`
4. Add DNS A record in Cloudflare
5. Provision TLS certificate via cert-manager
6. Deploy and set up initial admin account
7. Verify health endpoints and UI accessibility at `https://id.fluxvale.com`

## References

- Parent epic: `fluxvale-nna`
- Authentik Helm chart: https://docs.goauthentik.io/install-config/install/kubernetes/
- Existing Traefik config: `infra/helm/`
- Existing cert-manager setup: see `docs/beads/fluxvale-m71/`
- Cloudflare DNS: same pattern as other control plane subdomains

## Validation

- [ ] Authentik UI accessible at `https://id.fluxvale.com`
- [ ] Health endpoint returns 200
- [ ] Admin login works with initial account
- [ ] TLS certificate valid (not self-signed)
- [ ] Pod resource usage within budget (~2GB RAM)

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
