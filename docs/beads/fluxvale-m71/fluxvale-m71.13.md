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

Executed on live Netcup server (159.195.151.119) on 2026-05-21:

- **Pre-flight issue:** The `cloudflare-api-token` Secret contained placeholder value `test-token-replace-later`. Re-running the `fnox` role synced the real `cfut_...` token from Bitwarden.
- **Pre-flight bugfix:** The `cert_manager` role (m71.12) had outer double quotes in `failed_when` Jinja2 expressions, causing Ansible 2.14+ to reject them as non-boolean strings on re-run. Fixed by removing the outer quotes in all three pod verification tasks.
- **ClusterIssuers:**
  ```
  kubectl get clusterissuer
  NAME                    READY   AGE
  letsencrypt-production  True    5m
  letsencrypt-staging     True    5m
  ```
- **Test Certificate (staging):**
  ```
  kubectl get certificate -n platform
  NAME              READY   SECRET                AGE
  test-fluxvale-app True    test-fluxvale-app-tls 4m
  ```
  - Issued by `letsencrypt-staging` ClusterIssuer
  - Took ~3 minutes (multiple ACME retries — staging server is slower)
- **Production wildcard Certificate:**
  ```
  kubectl get certificate -n platform
  NAME                 READY   SECRET                     AGE
  wildcard-fluxvale-app True  wildcard-fluxvale-app-tls  4m
  ```
  - Covers `*.fluxvale.app` and `fluxvale.app`
  - Took ~3 minutes
- **whoami test stack:**
  ```
  kubectl get deployment,service,ingressroute -n platform
  NAME                      READY   UP-TO-DATE   AVAILABLE
  deployment.apps/whoami    1/1     1            1
  NAME                 TYPE        CLUSTER-IP     PORT(S)
  service/whoami       ClusterIP   10.43.65.123   80/TCP
  NAME                              AGE
  ingressroute.traefik.io/whoami    4m
  ```
- **All acceptance criteria met:**
  - ✅ ClusterIssuer created with DNS-01 solver (staging + production)
  - ✅ Cloudflare API token stored as K8s secret and used by both issuers
  - ✅ Test certificate issued for `test.fluxvale.app` via staging
  - ✅ Production wildcard certificate issued for `*.fluxvale.app`
  - ✅ Test IngressRoute + whoami backend deployed for live TLS validation

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-21
- **Closed at:** 2026-05-21
- **Merged via:** PR #70
- **Outcome:** Created `cert_manager_issuers` Ansible role with two Let's Encrypt ClusterIssuers (staging + production) using Cloudflare DNS-01. Issued staging test cert for `test.fluxvale.app` and production wildcard cert for `*.fluxvale.app`. Deployed whoami test stack for live TLS validation. Fixed pre-existing `failed_when` bug in m71.12's `cert_manager` role for Ansible 2.14+ compatibility.
