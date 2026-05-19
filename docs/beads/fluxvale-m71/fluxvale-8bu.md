# beads Task: 8bu — DNS Configuration

**Beads ID:** `fluxvale-8bu`
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`
**Priority:** P0
**Status:** In Progress

## Goal

Configure Cloudflare DNS so that `www.fluxvale.com`, `staging.fluxvale.com`, and `*.fluxvale.app` resolve to the Netcup server (`159.195.151.119`) through Cloudflare's proxy, with `fluxvale.com` redirecting to `www.fluxvale.com`.

## Context

This is Task 2.8 of the Server Provisioning epic (m71). It follows k3s installation (m71.5, m71.6, m71.7) and FluxCD operator install (m71.8). It is a prerequisite for:
- Traefik IngressRoute (m71.10 / m71.11) — ingress needs a public hostname
- cert-manager ClusterIssuer (m71.13) — Let's Encrypt DNS-01 validates against public DNS
- FluxVale Deployment (m71.17 / fluxvale-0ag) — the app needs reachable URLs

Both domains (`fluxvale.com`, `fluxvale.app`) are registered at **Namecheap**. The Netcup server public IP is **159.195.151.119**.

Staging and production run on the same physical server (logical separation via k3s namespaces). They are distinguished by subdomain, not by IP.

## Decisions

- **Manual dashboard configuration** (not IaC). Cloudflare DNS is a one-time admin task for the MVP. The architecture does not include an OpenTofu provider for Cloudflare, and Ansible's `community.general.cloudflare_dns` module adds complexity for a single setup. Steps will be documented in the beads task doc for reproducibility; automation can be added later if multi-region scaling makes it worthwhile.
- **A records for all entries** (not CNAME wildcard). Cloudflare supports wildcard A records pointing directly to the origin IP. This avoids CNAME flattening edge cases and keeps the record set simple:
  - `fluxvale.com` → A → `159.195.151.119`
  - `www.fluxvale.com` → A → `159.195.151.119`
  - `staging.fluxvale.com` → A → `159.195.151.119`
  - `*.fluxvale.app` → A → `159.195.151.119`
  - `fluxvale.app` → A → `159.195.151.119` (required as the apex target when wildcard is A)
- **Proxied (orange cloud) for all A records**. This enables Cloudflare CDN, DDoS protection, and Universal SSL at the edge.
- **Cloudflare SSL/TLS mode: Full (strict)**. The origin (Traefik + cert-manager) will present a valid Let's Encrypt certificate. Full (strict) prevents downgrade attacks and is required for a hosting platform.
- **MX records for Neo Mail** included in scope, since the `terence@fluxvale.com` address is already referenced in architecture docs. Neo Mail setup details will be sourced from Neo's dashboard.
- **No additional subdomains for the control-plane API**. The Phoenix API is served from `https://www.fluxvale.com/api/...` (path-based routing), not a separate `api.` subdomain. This matches the deployment acceptance criteria in `fluxvale-0ag`.
- **www-canonical for fluxvale.com**. `fluxvale.com` (naked domain) redirects to `www.fluxvale.com` via a Cloudflare Page Rule / Redirect Rule. This applies only to `fluxvale.com`; `fluxvale.app` does not have a `www` redirect — its apex (`fluxvale.app`) serves as the landing page and wildcard handles subdomains.
- **Cloudflare nameservers for both domains**: `ivy.ns.cloudflare.com` and `tosana.ns.cloudflare.com`
- **API canonical URL is `www.fluxvale.com/api/...`**. While `fluxvale.com/api/...` works via 301 redirect, POST/PUT/PATCH requests may have edge cases with body/header forwarding on redirect. API consumers should use `www` directly.

## DNS Records Created

### Domain: `fluxvale.com`

| Type | Name | Content | Proxy Status | TTL |
|---|---|---|---|---|
| A | `@` (root) | `159.195.151.119` | Proxied | Auto |
| A | `www` | `159.195.151.119` | Proxied | Auto |
| A | `staging` | `159.195.151.119` | Proxied | Auto |

**Redirect Rule (Cloudflare dashboard → Rules → Redirect Rules):**
- When: `http.host eq "fluxvale.com"`
- Then: Dynamic → `https://www.fluxvale.com${http.request.uri}` with status **301**
- Preserve query string: Enabled

### Domain: `fluxvale.app`

| Type | Name | Content | Proxy Status | TTL |
|---|---|---|---|---|
| A | `@` (root) | `159.195.151.119` | Proxied | Auto |
| A | `*` (wildcard) | `159.195.151.119` | Proxied | Auto |

### MX Records for Neo Mail

Imported automatically from Namecheap during Cloudflare onboarding. Verified working — `terence@fluxvale.com` receives mail.

## SSL/TLS Configuration

| Domain | Mode |
|---|---|
| `fluxvale.com` | Full (strict) |
| `fluxvale.app` | Full (strict) |

## References

- Parent epic: `fluxvale-m71`
- Precedes: `fluxvale-m71.10` (Traefik Helm), `fluxvale-m71.11` (Traefik IngressRoute), `fluxvale-m71.13` (cert-manager ClusterIssuer), `fluxvale-m71.17` (GitOps Kustomization / deployment)
- Blocks: `fluxvale-0ag` (Task 2.9: FluxVale Deployment)
- Server IP: `159.195.151.119` (from `infra/ansible/inventory.yml`)
- Architecture: `docs/infra/architecture.md` (Cloudflare Edge Layer section)
- cert-manager DNS-01: `docs/beads/fluxvale-m71/fluxvale-5au.md`
- Deployment criteria: `docs/beads/fluxvale-m71/fluxvale-0ag.md`

## Validation

All checks executed from external host on 2026-05-19:

### `fluxvale.com` (redirect)
```
curl -I https://fluxvale.com
HTTP/2 301
location: https://www.fluxvale.com/
server: cloudflare
cf-ray: 9fe061701f0344b2-SIN
```
✅ Redirects to `www.fluxvale.com` with Cloudflare proxy confirmed.

### `www.fluxvale.com`
```
curl -I https://www.fluxvale.com
HTTP/2 521
server: cloudflare
cf-ray: 9fe0617cae6bfde8-SIN
```
✅ Resolves through Cloudflare. HTTP 521 = "Web Server Is Down" — expected because Traefik is not yet installed (m71.10). Cloudflare is successfully reaching the origin IP and reporting the connection failure.

### `staging.fluxvale.com`
```
curl -I https://staging.fluxvale.com
HTTP/2 521
server: cloudflare
cf-ray: 9fe0617dcbd19daa-SIN
```
✅ Same as above — DNS resolves through Cloudflare, origin not yet serving HTTPS.

### `fluxvale.app`
```
curl -I https://fluxvale.app
HTTP/2 521
server: cloudflare
cf-ray: 9fe06797cf3ba082-SIN
```
✅ Resolves through Cloudflare.

### `*.fluxvale.app` (wildcard)
```
curl -I https://test.fluxvale.app
HTTP/2 521
server: cloudflare
cf-ray: 9fe067987b64fd0f-SIN
```
✅ Wildcard record working — any subdomain resolves through Cloudflare.

### SSL/TLS Mode
Confirmed in Cloudflare dashboard: both domains set to **Full (strict)**.

### DNS Nameservers
Verified via WHOIS: both `fluxvale.com` and `fluxvale.app` use `ivy.ns.cloudflare.com` and `tosana.ns.cloudflare.com`.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-18
- **Closed at:** 2026-05-19
- **Merged via:** PR #XX
- **Outcome:** Both domains (`fluxvale.com`, `fluxvale.app`) migrated to Cloudflare DNS with nameservers `ivy.ns.cloudflare.com` / `tosana.ns.cloudflare.com`. A records created for `www.fluxvale.com`, `staging.fluxvale.com`, `fluxvale.app`, and `*.fluxvale.app`, all proxied. `fluxvale.com` redirects to `www.fluxvale.com` via Cloudflare Redirect Rule with query string preservation. SSL/TLS mode set to Full (strict) on both domains. MX records preserved — Neo Mail continues working. All validation checks pass (301 redirect, wildcard resolution, Cloudflare proxy headers, SSL mode).
