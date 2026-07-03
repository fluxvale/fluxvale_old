# fluxvale-y37 — Managed SSO via PocketID (native OIDC + Traefik forward-auth)

**Type:** epic · **Priority:** P2 (post-launch) · **Status:** OPEN
**Depends on:** `fluxvale-0t1` (PocketID must be a catalog app first)

## Goal
"Deploy PocketID once, protect all your apps with passkeys." A platform feature that auto-wires user apps to the user's PocketID pod for single sign-on — a potential killer differentiator.

## Why it's viable (researched)
- **Cross-namespace networking already works** — no NetworkPolicy blocks pod-to-pod traffic; apps reach each other via `<service>.<namespace>.svc.cluster.local`.
- **Public subdomains already assigned** by the deployer — required for the OIDC browser redirect dance.
- **PocketID is a Go REST backend with API keys** — programmatic OIDC-client creation is possible (not UI-only).
- **FluxVale runs Traefik** — supports a `forward-auth` middleware, enabling app-agnostic protection.

## Two integration models (both needed — the launch catalog exercises each)
**Model A — App-native OIDC (env-var injection).** FluxVale calls PocketID's API to mint an OIDC client, then injects `OIDC_ISSUER` / `OIDC_CLIENT_ID` / `OIDC_CLIENT_SECRET` into the app's env secret. Requires catalog metadata declaring "OIDC-capable" + the app's env-var names.
- ✅ Candidate: **Kavita** (native OIDC since v0.8.8; official PocketID guide exists).

**Model B — Traefik forward-auth (app-agnostic).** Add a `forward-auth` middleware to an app's IngressRoute so unauthenticated users redirect to PocketID. Protects ANY app regardless of its auth support. Likely needs an oauth2-proxy forwarder translating to PocketID.
- ✅ Candidate: **SilverBullet** (intentionally shared-secret-only via `SB_USER`; cannot do native OIDC).

## What it requires (to decompose when prioritized)
1. Catalog metadata: AppVersion declares OIDC capability + env-var contract (Model A).
2. OIDC-client provisioning service: FluxVale calls PocketID API to create/revoke clients per app.
3. Forward-auth middleware template on the IngressRoute (Model B) + oauth2-proxy forwarder.
4. Secret injection of issuer/credentials into downstream apps.
5. Lifecycle coupling: PocketID pod must exist first; handle PocketID destroy → downstream loses SSO.
6. UX: "Protect with PocketID" toggle per app; SSO health/status.

## Decisions (to make when prioritized)
- v1 scope: Model A only, Model B only, or both?
- Issuer URL: public PocketID subdomain vs internal cluster DNS.
- Auto-create clients on app deploy, or require an explicit user toggle?

## References
- Depends on `fluxvale-0t1`.
- PocketID: https://github.com/pocket-id/pocket-id (port 1411, `/data`, SQLite/Postgres, passkey OIDC).
- Kavita OIDC: v0.8.8 release; PocketID↔Kavita guide.
- SilverBullet auth: https://silverbullet.md/Authentication
- Deployer: `apps/platform/lib/flux_vale/clients/k8s/resources/{service,ingress}.ex`; Traefik IngressRoute CRD.
