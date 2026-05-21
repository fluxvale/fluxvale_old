# beads Task: m71.13 — Let's Encrypt ClusterIssuer (Cloudflare DNS-01)

## Goal

Create a cert-manager ClusterIssuer for Let's Encrypt using the Cloudflare DNS-01 challenge solver, enabling wildcard TLS certificates (`*.fluxvale.app`) on the k3s cluster.

## Context

This is Task 2.5b of the Server Provisioning epic (m71). It follows cert-manager Helm installation (m71.12) and precedes CloudNativePG (m71.14) and CI Docker Images (m71.16). TLS is required before any application ingress can serve HTTPS traffic.

Current state:
- cert-manager v1.17.2 is installed and running in the `platform` namespace (m71.12)
- Traefik is serving `websecure` (443) and `stagingsecure` (8443) entrypoints (m71.10/m71.11)
- The `cloudflare-api-token` Kubernetes Secret already exists in the `platform` namespace, created by the `fnox` role (m71.3c) via Bitwarden Secrets Manager
- DNS for `fluxvale.app` is managed in Cloudflare
- No ClusterIssuer or Certificate resources have been created yet

Key considerations:
- **DNS-01 is required for wildcards**: HTTP-01 challenge cannot issue wildcard certificates. Since FluxVale assigns subdomains dynamically (`*.fluxvale.app`), a wildcard certificate is the pragmatic launch choice.
- **Cloudflare API token scope**: The token must have `Zone:DNS:Edit` permission for the `fluxvale.app` zone.
- **Let's Encrypt staging vs production**: We will create a `letsencrypt-staging` ClusterIssuer first for safe testing, then a `letsencrypt-production` ClusterIssuer. Staging certificates are not trusted by browsers but have much higher rate limits.
- **Single-node, single-cluster**: Both staging and production namespaces share the same cluster. The ClusterIssuer is cluster-scoped, so one issuer serves all namespaces.

## Decisions

- **Separate role `cert_manager_issuers`**: Following the traefik → traefik_routing pattern (m71.10 → m71.11), we create a new focused role rather than modifying the closed `cert_manager` role. This keeps roles small and single-purpose.
- **ClusterIssuer (not Issuer)**: ClusterIssuers are cluster-scoped and can be referenced from any namespace. This avoids duplicating issuer config in `fluxvale-staging` and `fluxvale-production`.
- **Two ClusterIssuers**: `letsencrypt-staging` and `letsencrypt-production`. Staging is used for test Certificates to avoid hitting production rate limits during validation. Production is the real issuer for live traffic.
- **Cloudflare DNS-01 solver**: Uses the `cloudflare-api-token` Secret (already in `platform` namespace). cert-manager's Cloudflare webhook reads the token from this Secret to create/destroy DNS TXT records for ACME validation.
- **Manifest files**: Create concrete YAML manifests in `infra/kubernetes/cert-manager/`:
  - `clusterissuer-staging.yaml`
  - `clusterissuer-production.yaml`
  - `certificate-test.yaml` (for validation, using staging issuer)
- **Ansible applies manifests**: The `cert_manager_issuers` role copies manifests to the server and applies them with `kubectl apply -f`. Idempotent via `changed_when: "'unchanged' not in stdout"`.
- **Validation via Certificate resource**: Create a test Certificate for `*.fluxvale.app` against the staging issuer. Wait for `Ready=True`. Then create a production Certificate and verify the Secret exists.
- **Secret namespace**: The `cloudflare-api-token` Secret lives in `platform` namespace, but cert-manager can reference it from any namespace when using a ClusterIssuer (it resolves cross-namespace references for DNS provider secrets). Actually, per cert-manager docs, the Secret for a DNS-01 solver can be in any namespace as long as it's referenced correctly. We will keep it in `platform` where fnox placed it.
- **Bootstrap integration**: Add `cert_manager_issuers` role to `playbooks/bootstrap.yml` after `cert_manager`.
- **Test IngressRoute + whoami backend**: Added a full test stack (`deployment-whoami.yaml`, `service-whoami.yaml`, `ingressroute-test.yaml`) so we can `curl -v https://test.fluxvale.app` against a live backend with the production wildcard certificate.
- **⚠️ Live server execution required**: This role will be executed against the live Netcup server (159.195.151.119). cert-manager will create real DNS TXT records in Cloudflare during ACME validation. No rollback needed for ClusterIssuers (they are harmless until a Certificate is created), but the test Certificate will issue a real (staging) cert.

## References

- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.12` (cert-manager Helm), `fluxvale-m71.3c` (fnox secrets — `cloudflare-api-token`)
- Blocks: `fluxvale-m71.14` (CloudNativePG — may want TLS for PostgreSQL connections), `fluxvale-m71.16` (CI Docker Images — may need registry TLS)
- cert-manager Cloudflare DNS-01 docs: https://cert-manager.io/docs/configuration/acme/dns01/cloudflare/
- cert-manager ClusterIssuer docs: https://cert-manager.io/docs/concepts/issuer/
- Existing fnox secret: `infra/ansible/roles/fnox/defaults/main.yml` (creates `cloudflare-api-token` in `platform`)
- Existing cert-manager role: `infra/ansible/roles/cert_manager/`
- Existing Traefik entrypoints: `infra/helm/traefik/values-baremetal.yaml` (websecure/stagingsecure)

## Validation

_To be completed during implementation._

Planned validation steps:
- `kubectl get clusterissuer` shows both `letsencrypt-staging` and `letsencrypt-production` with `Ready=True`
- `kubectl describe clusterissuer letsencrypt-staging` shows no error events
- `kubectl get certificate -n platform` shows test certificate `Ready=True`
- `kubectl get secret -n platform` shows the issued TLS secret exists (e.g., `wildcard-fluxvale-app-tls`)
- `kubectl describe certificate -n platform` shows the Certificate was issued by the expected ClusterIssuer
- `curl -v https://test.fluxvale.app` or `openssl s_client -connect test.fluxvale.app:443` shows a valid certificate (for production issuer) — depends on having a test IngressRoute pointing to a backend
- Staging certificate is explicitly not browser-trusted (verify with `openssl` that the issuer is `(STAGING) Let's Encrypt`)

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-21
- **Closed at:** 
- **Merged via:** 
- **Outcome:** 
