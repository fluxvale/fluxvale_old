# fluxvale-m71.6 — k3s Namespace Scaffolding

## Goal

Create the foundational Kubernetes namespaces on the k3s cluster for logical separation of staging, production, platform services, and monitoring workloads.

## Context

Task 2.2b in the Server Provisioning epic. After k3s is installed (2.2a), the cluster is empty except for the default namespaces. Before installing platform services (Traefik, cert-manager, CloudNativePG) or deploying applications, we need dedicated namespaces with appropriate resource boundaries.

## Decisions

- **Dedicated `namespaces` Ansible role**: Kept separate from the `k3s` role (which focuses on node installation) and the `platform` role (which will handle Helm charts). This makes the namespace scaffolding reusable and clear.
- **ResourceQuota on staging only**: The staging namespace gets a ResourceQuota to prevent runaway workloads during development/testing. Production and platform/monitoring namespaces are left unrestricted initially — platform services will have their own resource limits via Helm values, and production limits will be defined per-deployment.
- **Quota values** (single-node Netcup RS 2000 G12 — 8 vCPU, 32 GB RAM):
  - CPU requests: 4, limits: 8
  - Memory requests: 8Gi, limits: 16Gi
  - Pods: 30
  These are configurable via `namespaces_staging_resource_quota` in role defaults.
- **Idempotent namespace creation**: Uses `kubectl create namespace --dry-run=client -o yaml | kubectl apply -f -` to avoid failures on re-runs.

## Acceptance Criteria

- [x] Namespace `fluxvale-staging` exists with ResourceQuota
- [x] Namespace `fluxvale-production` exists
- [x] Namespace `platform` exists
- [x] Namespace `monitoring` exists
- [x] `namespaces` role included in `bootstrap.yml` after `k3s`
- [x] ansible-lint passes
- [x] Syntax check passes

## Reference

- Role: `infra/ansible/roles/namespaces/`
- Playbook: `infra/ansible/playbooks/bootstrap.yml`
- Parent epic: `fluxvale-m71` — Server Provisioning (Ticket 2.0)

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-18
- **Merged via:** PR #42
- **Outcome:** Created the `namespaces` Ansible role that creates `fluxvale-staging`, `fluxvale-production`, `platform`, and `monitoring` namespaces on the k3s cluster, with a ResourceQuota applied to `fluxvale-staging`. Role integrated into the bootstrap playbook and tested successfully on the live Netcup server.
