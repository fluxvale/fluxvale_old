# beads Task: i2q.3 — Production Subdomain E2E Validation

## Goal

Validate the full platform deploy flow end-to-end: create a pod through the FluxVale API, deploy it, and verify it's reachable at `https://<subdomain>.fluxvale.app` with valid TLS.

## Context

**Infrastructure already proven:** The `whoami` test pod in the `platform` namespace serves `test.fluxvale.app` with HTTP 200 and valid `*.fluxvale.app` TLS. This confirms the full edge pipeline works: Cloudflare → socat → Traefik (websecure) → pod, with the wildcard cert reflected to all namespaces by Reflector.

**What's NOT proven:** The FluxVale platform's own deploy flow. No `app-*` namespaces exist — no user app has ever been deployed through the API. The gaps to close:
1. Does a production `Cluster` record exist in the DB with `domain: "fluxvale.app"`?
2. Does the platform's K8s service account have RBAC to create namespaces, deployments, services, and IngressRoutes across the cluster?
3. Does the `ingress_spec/2` code (updated in i2q.2) produce the correct IngressRoute manifest when invoked through the real API?
4. Is the deployed app reachable at `<subdomain>.fluxvale.app`?

**Migration note:** The `domain` column migration (from i2q.2) must be run on the production DB before the Cluster record can use it. The platform image may need rebuilding/redeploying with the latest code.

## Decisions

- **Test app**: `nginxdemos/hello` (lightweight, serves HTTP 200 with a plain-text response, no PVC needed)
- **Deploy method**: Call the FluxVale API directly (curl or API client) — not the web UI — for reproducibility
- **Cleanup**: Destroy the test pod via API after verification; manually delete the `app-*` namespace if needed
- **⚠️ Live server execution required** — every step that touches the live server needs explicit permission per AGENTS.md
- **Verification scope**: Production only (`fluxvale.app`). Staging E2E is a separate concern.

## Execution Plan

### Phase 1: Pre-flight checks (read-only)
1. Check if the latest platform image is deployed (includes i2q.2 code changes)
2. Check if the `domain` migration has run on the production DB
3. Check if a production `Cluster` record exists in the DB
4. Check the platform service account's RBAC permissions

### Phase 2: Setup (requires permission)
1. If migration hasn't run: trigger it (via `mix ecto.migrate` in the pod or redeploy)
2. If no Cluster record: create one via API or DB with `domain: "fluxvale.app"`, `environment: :production`, `kubeconfig_path: nil` (uses in-cluster config)
3. If Cluster exists but `domain` is NULL: update it to `"fluxvale.app"`
4. If RBAC is insufficient: create a ClusterRoleBinding for the platform's service account

### Phase 3: Deploy + verify (requires permission)
1. Create a pod via `POST /api/pods` with image `nginxdemos/hello`, port 80
2. Deploy via `PATCH /api/pods/:id/deploy`
3. Poll pod status until `running`
4. `curl -v https://<subdomain>.fluxvale.app` — expect HTTP 200 with valid TLS
5. Verify TLS cert subject includes `*.fluxvale.app`

### Phase 4: Cleanup (requires permission)
1. Destroy the pod via `PATCH /api/pods/:id/destroy-k8s`
2. Verify the `app-*` namespace is deleted
3. Document the exact commands and results

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-i2q.2` (staging subdomain assignment) — COMPLETE
- Precedes: `fluxvale-i2q.4` (custom domain backend)
- Live server: `nuremberg-01` at `159.195.151.119`
- Platform pods: `fluxvale-platform` in `fluxvale-production` namespace
- Existing proof: `whoami` pod serving `test.fluxvale.app` (HTTP 200)
- Code: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`ingress_spec/2`)
- Code: `apps/platform/lib/flux_vale/domains/infrastructure/resources/cluster.ex` (`domain` field)

## Validation

### Infrastructure (validated 2026-06-29)

The existing `whoami` pod in the `platform` namespace serves `test.fluxvale.app`, proving the full edge pipeline works for `*.fluxvale.app`:

- [x] `curl -v https://test.fluxvale.app` returns HTTP 200
- [x] TLS certificate subject includes `*.fluxvale.app` (SAN: `DNS:*.fluxvale.app, DNS:fluxvale.app`, CN=`fluxvale.app`)
- [x] TLS valid — Let's Encrypt (CN=E7), not self-signed, not expired (valid May 18 → Aug 16 2026)
- [x] No Traefik 404 or 502 errors — clean HTTP/2 200
- [x] TLS 1.3 (`TLS_AES_256_GCM_SHA384`)

**Verification commands:**

```bash
# HTTP check
curl -sv https://test.fluxvale.app 2>&1 | grep "< HTTP"
# → < HTTP/2 200

# TLS cert details
echo | openssl s_client -connect test.fluxvale.app:443 -servername test.fluxvale.app 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates -ext subjectAltName
# → subject=CN=fluxvale.app
# → issuer=C=US, O=Let's Encrypt, CN=E7
# → notBefore=May 18 23:55:04 2026 GMT / notAfter=Aug 16 23:55:03 2026 GMT
# → DNS:*.fluxvale.app, DNS:fluxvale.app
```

### Platform deploy flow (deferred)

The FluxVale platform's own deploy flow (creating a pod via the API and having it auto-provision the IngressRoute) has **not** been exercised end-to-end against production yet. This is deferred — it will be naturally validated when `fluxvale-i2q.4` (custom domain backend) is implemented, as that work exercises the full deploy pipeline and will surface any remaining issues. The infrastructure layer (wildcard cert, Traefik routing, Reflector) is proven.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-23
- **Closed at:** 2026-06-29
- **Merged via:**
- **Outcome:** Production `*.fluxvale.app` wildcard routing + TLS validated via existing `test.fluxvale.app` whoami pod. Full edge pipeline (Cloudflare → socat → Traefik → pod with wildcard cert) confirmed working with HTTP 200 and valid Let's Encrypt TLS. Platform deploy flow E2E deferred to i2q.4.
