# beads Epic: i2q — Phase 1.5: Networking & DNS

## Goal

Enable real-world ingress reachability for customer pods via automatic subdomain assignment (`*.fluxvale.app`), and lay the groundwork for custom domain support. This epic transitions pod networking from "localhost-only dev mode" to "production-ready subdomains with TLS."

## Context

Server Provisioning (`fluxvale-m71`) delivered the entire K8s platform stack — k3s, Traefik, cert-manager, Cloudflare DNS, wildcard TLS certificate for `*.fluxvale.app`. However, the actual pod deployment code still routes to `localhost` for non-production environments, and production subdomains have never been end-to-end validated with a real deployed app.

This epic unblocks the MVP App Catalog (`fluxvale-0t1`) and Billing (`fluxvale-bzf`) because both require working public URLs for customer apps.

**Current state (post-m71):**

| Component | Status |
|---|---|
| Cloudflare DNS | ✅ A records + wildcard for `*.fluxvale.app` → Netcup IP |
| Traefik ingress controller | ✅ Installed, `web`/`websecure` entrypoints configured |
| cert-manager + Let's Encrypt | ✅ Wildcard cert `*.fluxvale.app` ready in `platform` namespace |
| Backend subdomain generation | ✅ `GenerateSlugAndSubdomain` creates Haikunator-style names |
| Deployer IngressRoute creation | ✅ Creates Traefik CRD per pod, but domain logic is hardcoded |
| **DNS resolution for pod subdomains** | ❌ Not verified — `test.fluxvale.app` exists but no live app tests it |
| **Staging environment subdomains** | ❌ Uses `localhost` — needs real staging subdomain |
| **Custom domain support** | ❌ Not implemented |
| **Domain management UI/API** | ❌ Not implemented |

## Subtasks

Created as child beads issues — linear dependency chain (each enables the next):

### i2q.1 — Wildcard Certificate Rollout to App Namespaces
**Goal:** The `*.fluxvale.app` wildcard cert is available in app namespaces so IngressRoutes can reference it without requesting new certs per pod.

- Copy wildcard secret from `platform` namespace into each app namespace at deploy time
- Add `tls_secret_name` option to `Ingress.create` spec; use it instead of `certResolver`
- Decision: copy-on-deploy (simpler than TLSStore/defaultCertificate)

### i2q.2 — Staging Subdomain Assignment  *(depends on i2q.1)*
**Goal:** Deployed pods in the staging cluster get real subdomains like `hidden-waterfall-4821.staging.fluxvale.app` instead of `hidden-waterfall-4821.localhost`.

- Add `domain` field to `Cluster` resource; move domain selection from hardcoded `if/else` to data-driven
- Staging cluster gets `domain: "staging.fluxvale.app"`
- Verify end-to-end: deploy a test pod, `curl https://<subdomain>.staging.fluxvale.app` returns the app

### i2q.3 — Production Subdomain End-to-End Validation  *(depends on i2q.2)*
**Goal:** Confirm that pods deployed to the production cluster are reachable via `https://<subdomain>.fluxvale.app`.

- Deploy a test pod to production namespace
- `curl -v https://<subdomain>.fluxvale.app` validates TLS + routing
- Document the verification steps
- Fix any issues found (Traefik rule, cert reference, DNS propagation)

### i2q.4 — Custom Domain Support (Backend)  *(depends on i2q.3)*
**Goal:** Users can assign their own domain to a pod, and cert-manager issues a dedicated TLS certificate for it.

- Create `Domain` Ash resource (separate table, not JSONB on Pod): `name`, `status` enum, `certificate_secret_name`, `belongs_to :pod`
- Per-domain `Certificate` CRD via HTTP-01 challenge (Traefik handles `/.well-known/acme-challenge/`)
- CNAME validation: ensure user's DNS points to our origin before cert issuance
- Extend `Ingress.create` to support additional `Host()` rules for custom domains
- MVP limit: 1 custom domain per pod

### i2q.5 — Domain Management API  *(depends on i2q.4)*
**Goal:** REST endpoints to list, add, and remove domains for a pod.

- `GET /api/pods/:id/domains` — list primary subdomain + custom domains
- `POST /api/pods/:id/domains` — add a custom domain (with CNAME validation)
- `DELETE /api/domains/:id` — remove a custom domain + clean up cert
- Authorization: only pod owner can manage domains (`relates_to_actor_via`)

### i2q.6 — Domain Management UI  *(depends on i2q.5)*
**Goal:** Frontend page/modal where users see and configure their pod's domains.

- Pod detail page shows primary subdomain (copy-to-clipboard)
- "Add Custom Domain" flow: input domain → CNAME instructions → validation → confirm
- Display TLS status per domain (pending / active / error)
- Remove custom domain button with confirmation

## Decisions

### 1. Staging Domain & TLS
- **staging.fluxvale.app** — not `staging.fluxvale.com`. The `.com` domain is for the control plane; `.app` is for customer apps. Staging is functionally a "customer app environment" even though it hosts our own apps.
- **Separate `*.staging.fluxvale.app` wildcard cert.** The existing `*.fluxvale.app` wildcard does NOT cover two-level-deep subdomains (`<slug>.staging.fluxvale.app`). A wildcard `*.fluxvale.app` only matches single labels (e.g. `staging.fluxvale.app`), not `foo.staging.fluxvale.app`. Therefore a dedicated `Certificate` CRD for `*.staging.fluxvale.app` is required, mirroring the production pattern. cert-manager + Cloudflare DNS-01 is already in place, so this is one additional manifest (`certificate-staging.yaml`).
- **URL format**: `<slug>.staging.fluxvale.app` (e.g. `hidden-waterfall-4821.staging.fluxvale.app`).

### 2. Custom Domain TLS Strategy
- **Per-domain Certificate** (not wildcard). For `myapp.example.com`, cert-manager creates a dedicated `Certificate` CRD with DNS-01 or HTTP-01. This is safer and more standard than asking users to delegate DNS to us.
- **CNAME prerequisite**: Before creating the Certificate, the backend will verify that the user's domain has a CNAME or A record pointing to our origin. This avoids ACME failures and gives us a clear error message.

### 3. DNS Management — No Cloudflare API Integration Yet
- For MVP, custom domains rely on the **user** configuring their own DNS. We do not write to Cloudflare (or any DNS provider) on behalf of users.
- Future: dynamic per-app A records via Cloudflare API when multi-region scaling makes it necessary.

### 4. IngressRoute TLS Reference
- App IngressRoutes should reference the wildcard cert secret directly instead of using `certResolver: letsencrypt`. This avoids rate-limiting and unnecessary cert issuance for every pod.
- Production clusters reference `wildcard-fluxvale-app-tls`; staging clusters reference `wildcard-staging-fluxvale-app-tls`.
- The `Ingress.create/4` spec needs a `tls_secret_name` option for this.

### 5. Scope Boundaries
- **IN scope**: Subdomain assignment, custom domain support, domain management API/UI, wildcard cert sharing.
- **OUT of scope**: Port management for non-HTTP apps, TCP/UDP ingress, CDN configuration per app, email (MX) for custom domains.

## Open Questions

1. Does `*.fluxvale.app` already resolve to the Netcup server? (m71/8bu says yes, but needs live verification.)
2. Is the wildcard cert secret (`wildcard-fluxvale-app-tls`) accessible from app namespaces, or only from `platform`?
3. ~~Should staging use the same `*.fluxvale.app` wildcard or a separate staging cert?~~ **Resolved:** Separate `*.staging.fluxvale.app` wildcard cert (Decision 1).
4. Do we need a `Domain` Ash resource (separate table) or can `custom_domains` live as a JSONB array on `Pod`?
5. For custom domains, should we support HTTP-01 (simpler, requires no DNS provider token) or DNS-01 (works behind proxies)?

## Validation

- [ ] A pod deployed to staging is reachable at `https://<subdomain>.staging.fluxvale.app`
- [ ] A pod deployed to production is reachable at `https://<subdomain>.fluxvale.app`
- [ ] Custom domain can be added to a pod and resolves with valid TLS
- [ ] Domain management API returns correct data and enforces ownership
- [ ] Frontend shows subdomain and allows custom domain configuration
- [ ] CI passes (backend + frontend tests, coverage maintained)

## References

- Parent epic: `fluxvale-m71` (Server Provisioning — COMPLETE)
- Blocks: `fluxvale-0t1` (MVP App Catalog), `fluxvale-bzf` (Billing & Payments)
- Cloudflare DNS config: `docs/beads/fluxvale-m71/fluxvale-8bu.md`
- Wildcard cert: `docs/beads/fluxvale-m71/fluxvale-m71.13.md`
- Traefik IngressRoute: `docs/beads/fluxvale-m71/fluxvale-m71.11.md`
- K8s Ingress module: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex`
- Pod resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`

## Completion

- **Status:** Open
- **Claimed at:** 
- **Closed at:** 
- **Merged via:** 
- **Outcome:** 
