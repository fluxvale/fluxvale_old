# beads Task: nna.1 — Deploy Authentik Infrastructure on K8s

## Goal

Authentik running in the K8s cluster with PostgreSQL backend, Redis, and workers. Accessible via Traefik ingress at `id.fluxvale.com`.

## Context

This is the first task in the Authentik OIDC epic (`fluxvale-nna`). Authentik will serve as the centralized identity provider for all FluxVale services. Before any OIDC integration can happen, the infrastructure needs to be deployed and reachable.

The deployment goes into the existing K8s cluster alongside the platform services. Authentik needs ~2GB RAM minimum (server + worker + Redis).

## Decisions

- **Helm chart** for deployment — consistent with the rest of the platform (Traefik, cert-manager).
- **Same K8s cluster**, different namespace: `identity`.
- **PostgreSQL**: dedicated CloudNativePG cluster (`authentik-db`) in the `identity` namespace. Authentik needs its own database; no shared platform DB.
- **TLS**: cert-manager issues a dedicated certificate for `id.fluxvale.com` via DNS-01 challenge (reuse existing Cloudflare API token).
- **DNS**: Cloudflare A record `id.fluxvale.com` → Netcup server IP.
- **Ingress**: Traefik IngressRoute CRD (not chart-managed ingress) for consistency with FluxVale routing patterns.
- **Resource budget**: ~2GB RAM — server 1Gi, worker 512Mi, Redis 256Mi.
- **Namespace**: `identity` added to the Ansible namespaces role.
- **Ansible role**: New `authentik` role for idempotent Helm deployment + K8s manifest application.
- **Secret key**: Managed by fnox/Bitwarden Secrets Manager (not auto-generated) via the `infrastructure` profile in the `fluxvale-infrastructure` project. The secret key is critical and must never change after first install.

## Implementation

### Files Created
- `infra/helm/authentik/values-baremetal.yaml` — Helm values for Authentik (server, worker, Redis, external PostgreSQL)
- `infra/ansible/roles/authentik/defaults/main.yml` — Ansible role defaults
- `infra/ansible/roles/authentik/tasks/main.yml` — Helm install, secret generation, manifest application, health checks
- `infra/kubernetes/identity/ingressroute-authentik.yaml` — Traefik IngressRoute for `id.fluxvale.com`
- `infra/kubernetes/identity/certificate-authentik.yaml` — cert-manager Certificate for `id.fluxvale.com`

### Files Modified
- `infra/ansible/roles/namespaces/defaults/main.yml` — Added `identity` namespace
- `infra/ansible/roles/postgresql_clusters/defaults/main.yml` — Added `authentik-db` cluster config
- `infra/ansible/roles/postgresql_clusters/tasks/main.yml` — Added authentik cluster creation, wait, and secret verification
- `infra/ansible/roles/postgresql_clusters/tasks/scheduled_backups.yml` — Added authentik to scheduled backups
- `infra/ansible/roles/postgresql_clusters/tasks/verify_backups.yml` — Added authentik to backup verification
- `infra/ansible/roles/fnox/defaults/main.yml` — Added `authentik-secret-key` to platform secrets
- `infra/ansible/playbooks/bootstrap.yml` — Added `authentik` role
- `infra/secrets/fnox.toml` — Added `AUTHENTIK_SECRET_KEY` mapping to BWS

## Steps

1. Write Helm values for Authentik (server, worker, Redis) ✅
2. Provision PostgreSQL database (CloudNativePG cluster `authentik-db` in `identity` namespace) ✅
3. Configure Traefik IngressRoute at `id.fluxvale.com` ✅
4. Add DNS A record in Cloudflare (manual — pending live deployment)
5. Provision TLS certificate via cert-manager ✅
6. Deploy and set up initial admin account (pending live deployment)
7. Verify health endpoints and UI accessibility at `https://id.fluxvale.com` (pending live deployment)

## References

- Parent epic: `fluxvale-nna`
- Authentik Helm chart: https://docs.goauthentik.io/install-config/install/kubernetes/
- Existing Traefik config: `infra/helm/`
- Existing cert-manager setup: see `docs/beads/fluxvale-m71/`
- Cloudflare DNS: same pattern as other control plane subdomains

## Validation

- [x] Authentik UI accessible at `https://id.fluxvale.com`
- [x] Health endpoint returns 200
- [x] Admin login works with initial account
- [x] TLS certificate valid (not self-signed)
- [x] Pod resource usage within budget (~2GB RAM)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-28
- **Closed at:** 2026-06-04
- **Merged via:** PR #114
- **Outcome:** Authentik deployed successfully on K8s. Helm values codified with worker memory 1Gi, Redis image pinned via digest, and Authentik image pinned to `2025.2.4`. Validated end-to-end on live server (nuremberg-01). `id.fluxvale.com` responsive. Worker OOMKills fixed.
