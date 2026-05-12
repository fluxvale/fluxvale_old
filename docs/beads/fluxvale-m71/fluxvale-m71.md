# Server Provisioning (Ticket 2.0) — Epic Overview

**Beads ID:** `fluxvale-m71`  
**Date:** May 9, 2026  
**Status:** In Progress  
**Priority:** P0  

## Goal

Automate the provisioning of the Netcup RS 2000 G12 server — from bare Debian 13 to three fully operational k3s clusters running FluxVale.

The entire process should be **reproducible**. If the server dies, we can stand up a replacement by running the provisioning tooling against a fresh Netcup server.

## Architecture

```
Internet → Cloudflare (DNS, DDoS, SSL)
              │
              ▼
      Netcup Server (Nuremberg, DE)
      ┌─────────────────────────────────────────────┐
      │  Debian 13                                    │
      │  ├── UFW (22, 80, 443, 8080, 8443)           │
      │  ├── fail2ban                                 │
      │  │                                            │
      │  ├── k3s-prod (port 6443)                    │
      │  │   ├── Traefik (ingress :80/:443)           │
      │  │   ├── cert-manager (Let's Encrypt)        │
      │  │   ├── CloudNativePG (PostgreSQL)           │
      │  │   ├── Grafana Alloy (→ Grafana Cloud)      │
      │  │   ├── FluxCD (GitOps operator)             │
      │  │   └── FluxVale (Phoenix + React)           │
      │  │                                            │
      │  ├── k3s-staging (port 6444)                 │
      │  │   ├── Traefik (ingress :8080/:8443)        │
      │  │   ├── cert-manager                         │
      │  │   ├── CloudNativePG                        │
      │  │   ├── FluxCD                               │
      │  │   └── FluxVale (staging)                   │
      │  │                                            │
      │  └── k3s-customer (port 6445)               │
      │      └── Customer app pods only              │
      │         (managed by Phoenix API)             │
      └─────────────────────────────────────────────┘
```

**Three-cluster architecture by design:**
- **k3s-prod** — Phoenix API, React frontend, platform services, Traefik (:80/:443)
- **k3s-staging** — Staging versions, isolated platform services (:8080/:8443)
- **k3s-customer** — Customer app pods only, managed imperatively by Phoenix API

**Multi-region by design:** Each region runs the same three-cluster pattern. Adding Singapore or US East later is a new inventory group and three `k3s` installations.

### Resource Notes

The current server (RS 2000 G12, 16 GB RAM) runs all three clusters. This is a **starting point**, not an architectural constraint. Vertical scaling happens when revenue supports it — the three-cluster design does not change, only the headroom increases.

## Automation Approach

**Ansible** for the server and cluster bootstrap layer:
- Idempotent — run repeatedly without side effects
- Multi-server ready — same playbooks work when adding a second Netcup node
- Self-documenting — playbook structure IS the documentation

**FluxCD** for the application deployment layer on **prod and staging only**:
- GitOps-native — app state lives in Git, not in Ansible templates
- Multi-region ready — bootstrap once per cluster, Flux watches the same repo

**Customer cluster** is managed imperatively by the Phoenix API via the K8s client library, not by FluxCD.

## Tasks

| Task | Beads ID | Description |
|------|----------|-------------|
| 2.1 | `fluxvale-k7d` | Base System Setup — Hardened Debian 13 with SSH, UFW, fail2ban |
| 2.2 | `fluxvale-v5n` | k3s Installation — Three independent clusters on same server |
| 2.3 | `fluxvale-deb` | FluxCD Bootstrap — GitOps operator on prod and staging |
| 2.4 | `fluxvale-j7w` | Traefik Ingress — Helm install on prod and staging |
| 2.5 | `fluxvale-5au` | cert-manager — Let's Encrypt TLS via Cloudflare DNS-01 |
| 2.6 | `fluxvale-17d` | CloudNativePG — PostgreSQL operator + clusters |
| 2.7 | `fluxvale-jfr` | Grafana Alloy — Metrics/logs to Grafana Cloud |
| 2.8 | `fluxvale-8bu` | DNS Configuration — Cloudflare A/CNAME records |
| 2.9 | `fluxvale-0ag` | FluxVale Deployment — GitOps deploy Phoenix + React |

## Dependency Graph

```
Task 2.1 (base system + firewall)
    │
    ▼
Task 2.2 (k3s install — three clusters)
    │
    ▼
Task 2.3 (FluxCD bootstrap — prod + staging)
    │
    ├─────────────────┬─────────────────┐
    ▼                 ▼                 ▼
Task 2.4 (Traefik)   Task 2.5 (cert-manager)   Task 2.6 (CloudNativePG)
    │                 │                          │
    └────────┬────────┘                          │
             ▼                                   │
      Task 2.8 (DNS)                             │
             │                                   │
             ▼                                   ▼
      Task 2.9 (FluxVale deployment) ────────────┘
              │
              ▼
      Task 2.7 (Grafana Alloy) ← can run anytime after k3s
```

## Epic Acceptance Criteria

- [ ] All three k3s clusters healthy and reachable
- [ ] Traefik serving HTTP/HTTPS on prod (:80/:443) and staging (:8080/:8443)
- [ ] DNS resolving to server through Cloudflare
- [ ] FluxVale app running on prod and staging via FluxCD
- [ ] Customer pods can be created via API and appear on k3s-customer
- [ ] Monitoring shipping metrics/logs to Grafana Cloud
- [ ] Entire process reproducible on a fresh Netcup server

## Out of Scope (Deferred)

| Item | Deferred To | Reason |
|------|-------------|--------|
| Automated backups (CloudNativePG → R2) | Task 2.6+ | Need Cloudflare R2 setup first |
| CI/CD Docker image builds | Task 2.9+ | GitHub Actions workflow, separate from provisioning |
| Multi-node k3s per cluster | Future | Single server for MVP; `--cluster-init` makes adding nodes easy |
| k3s upgrades | Ongoing | Manual or automated via Ansible |
| Image update automation | Future | FluxCD image-automation-controller |

## Reference

- `.agent_notes/docs/03_infrastructure_cost_and_pricing.md` — infrastructure strategy and costs
- Individual task docs in this directory for implementation details
