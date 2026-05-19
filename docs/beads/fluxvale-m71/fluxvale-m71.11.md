# beads Task: m71.11 — Traefik IngressRoute

## Goal
Configure Traefik to expose both production (ports 80/443) and staging (ports 8080/8443) entrypoints on the single-node k3s cluster, set up host-level port forwarding from standard ports to Traefik NodePorts, and create baseline IngressRoute CRDs for the `fluxvale-production` and `fluxvale-staging` namespaces.

## Context

This is Task 2.4b of the Server Provisioning epic (m71). It follows the Traefik Helm installation (m71.10), which deployed Traefik v3.3.6 in the `platform` namespace with NodePort services on 32080/32443.

Current state:
- Single k3s cluster (v1.36.0+k3s1) on the Netcup server
- Traefik running with entrypoints `web` (80→32080) and `websecure` (443→32443)
- Namespaces `fluxvale-staging` and `fluxvale-production` exist
- UFW allows 22/80/443; 8080/8443 are not yet open
- No IngressRoute CRDs have been applied yet
- The three-cluster architecture (prod/staging/customer) is planned (fluxvale-v5n) but not yet implemented

This task focuses on making the **existing single cluster** serve both production and staging traffic on distinct ports, so that future app deployments have their routing paths ready.

## Decisions

- **Single Traefik instance with multiple entrypoints**: Since there is only one k3s cluster, we add `staging` (8080) and `stagingsecure` (8443) entrypoints to the existing Traefik deployment rather than installing a second Traefik. This is the pragmatic path until `fluxvale-v5n` (three-cluster install) is implemented.
- **NodePort + iptables forwarding (not hostPort)**: The current Traefik pod runs as non-root (UID 65532, `drop ALL` capabilities). Binding to privileged ports via `hostPort` would require `NET_BIND_SERVICE` capability or root privileges, weakening the security posture. Keeping NodePort and adding host-level iptables rules preserves the existing hardening.
- **DNAT + REDIRECT rules for localhost**: `iptables -t nat` rules on both `PREROUTING` (external traffic) and `OUTPUT` (localhost/curl) chains so that `curl localhost:80` and `curl localhost:8080` both reach Traefik. `REDIRECT` is used on `OUTPUT` because `DNAT` to localhost does not work for packets originating on the host.
- **Persistent iptables via `iptables-persistent`**: Rules are saved to `/etc/iptables/rules.v4` and restored on boot via the `netfilter-persistent` service. This follows standard Debian practice.
- **New Ansible role `traefik_routing`**: A focused role that handles the Helm upgrade (to pick up new entrypoints), iptables rules, and IngressRoute manifest application. Keeping it separate from the `traefik` role (which is closed/complete) follows the project's small-role pattern. Role name uses underscores per `ansible-lint` requirements.
- **UFW changes in existing `ufw` role**: Add 8080/tcp and 8443/tcp to `ufw_allowed_ports` in `defaults/main.yml`. The `traefik_routing` role will run after `ufw` in the bootstrap playbook, so the ports are open when iptables rules are applied.
- **IngressRoute manifests as concrete resources**: Create `infra/kubernetes/ingress-routes/production.yaml` and `staging.yaml` — minimal IngressRoutes that specify the correct `entryPoints` for their environment. They do not need active backend services yet; their purpose is to establish the routing baseline. A temporary `whoami` test service will be deployed during validation and then removed.
- **Helm upgrade is idempotent**: The `traefik_routing` role will copy the updated `values-baremetal.yaml` (with staging entrypoints) and run `helm upgrade --install`, which is safe to repeat.
- **⚠️ Live server execution required**: This role will be executed against the live Netcup server (159.195.151.119). Firewall and iptables changes affect active traffic. Validation must be done carefully; rollback is `iptables -t nat -F` and `ufw delete allow 8080` if needed.

## References

- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.10` (Traefik Helm install)
- Blocks: `fluxvale-m71.16` (CI Docker Images)
- Original epic task: `fluxvale-j7w` (Task 2.4: Traefik Ingress)
- Three-cluster plan (not yet implemented): `fluxvale-v5n`
- Traefik entrypoints docs: https://doc.traefik.io/traefik/routing/entrypoints/
- Existing Traefik values: `infra/helm/traefik/values-baremetal.yaml`
- Existing IngressRoute template: `infra/kubernetes/templates/ingress.yaml`
- Existing UFW role: `infra/ansible/roles/ufw/`

## Validation

_To be completed during implementation._

Planned validation steps:
1. **Helm upgrade**: `helm list -n platform` shows Traefik revision incremented; new entrypoints visible in Traefik pod args
2. **Service NodePorts**: `kubectl get svc -n platform` shows ports 80:32080, 443:32443, 8080:32081, 8443:32444
3. **iptables rules**: `iptables -t nat -L` shows REDIRECT rules for 80→32080, 443→32443, 8080→32081, 8443→32444
4. **UFW**: `ufw status` shows 8080/tcp and 8443/tcp as allowed
5. **curl localhost**: `curl -v localhost` returns HTTP 404 from Traefik; `curl -v localhost:8080` also returns HTTP 404
6. **IngressRoute CRDs**: `kubectl get ingressroute -n fluxvale-production` and `kubectl get ingressroute -n fluxvale-staging` show the baseline resources
7. **Idempotency**: Re-running the `traefik_routing` role results in `changed=0` for iptables rules and Helm upgrade

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-19
- **Closed at:** _TBD_
- **Merged via:** _TBD_
- **Outcome:** _TBD_
