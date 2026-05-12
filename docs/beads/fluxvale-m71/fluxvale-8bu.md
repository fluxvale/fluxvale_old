# Task 2.8: DNS Configuration

**Beads ID:** `fluxvale-8bu`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P0  
**Status:** Open

## Goal

Cloudflare DNS pointing to the Netcup server.

**Prerequisite:** Domains (`fluxvale.com`, `fluxvale.app`) registered at **Namecheap**. Change nameservers to Cloudflare's pair.

## Step 1 — Namecheap

- [ ] Change nameservers to Cloudflare's pair

## Step 2 — Cloudflare Dashboard

- [ ] Add both domains to Cloudflare
- [ ] Create A record: `fluxvale.com` → server public IP (proxied)
- [ ] Create A record: `app.fluxvale.com` → server public IP (proxied)
- [ ] Create A record: `staging.fluxvale.com` → server public IP (proxied) — points to staging Traefik
- [ ] Create wildcard CNAME: `*.fluxvale.app` → `fluxvale.app` (or A record to server IP)
- [ ] Create MX records for Neo Mail
- [ ] Cloudflare SSL mode: Full (strict)

## Acceptance Criteria

- [ ] `dig fluxvale.com` resolves to Cloudflare IPs
- [ ] `curl https://fluxvale.com` reaches the server through Cloudflare
- [ ] `curl https://staging.fluxvale.com` reaches staging
