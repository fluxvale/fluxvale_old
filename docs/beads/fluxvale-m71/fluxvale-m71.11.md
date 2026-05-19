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
- **NodePort + socat forwarding (not hostPort)**: The current Traefik pod runs as non-root (UID 65532, `drop ALL` capabilities). Binding to privileged ports via `hostPort` would require `NET_BIND_SERVICE` capability or root privileges, weakening the security posture. Keeping NodePort and adding host-level `socat` systemd services preserves the existing hardening.
- **socat systemd services for port forwarding**: Four systemd services (`traefik-port-forward-{80,443,8080,8443}`) run `socat TCP-LISTEN:<host_port>,fork,reuseaddr TCP:127.0.0.1:<node_port>` to forward traffic from standard ports to Traefik NodePorts. This is more reliable than iptables REDIRECT in a kube-router environment, where iptables OUTPUT/PREROUTING REDIRECT rules conflict with KUBE-SERVICES/KUBE-NODEPORTS chain processing. Performance note: `fork` spawns a new process per TCP connection — fine for current single-node traffic, but a known bottleneck if traffic scales before the three-cluster architecture (`fluxvale-v5n`) lands.
- **UFW changes in existing `ufw` role**: Add 8080/tcp and 8443/tcp to `ufw_allowed_ports` in `defaults/main.yml`.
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

Executed on live Netcup server (159.195.151.119) on 2026-05-19:

- **Helm upgrade**:
  ```
  helm list -n platform
  NAME    NAMESPACE  REVISION  STATUS    CHART           APP VERSION
  traefik platform   8         deployed  traefik-35.2.0  v3.3.6
  ```
- **Service NodePorts**:
  ```
  NAME      TYPE       CLUSTER-IP      EXTERNAL-IP   PORT(S)
  traefik   NodePort   10.43.164.130   <none>        8080:32081/TCP,8443:32444/TCP,80:32080/TCP,443:32443/TCP
  ```
- **socat services**:
  ```
  systemctl status traefik-port-forward-80
  Active: active (running) ...
  ```
  All 4 services (80, 443, 8080, 8443) active and running.
- **UFW**:
  ```
  ufw status | grep -E '(8080|8443)'
  8080/tcp                   ALLOW       Anywhere                   # Staging HTTP
  8443/tcp                   ALLOW       Anywhere                   # Staging HTTPS
  ```
- **curl localhost**:
  ```
  curl http://localhost       → 404 (prod Traefik)
  curl http://localhost:8080  → 404 (staging Traefik)
  ```
- **curl external IP**:
  ```
  curl http://159.195.151.119:80    → 404
  curl http://159.195.151.119:8080  → 404
  ```
- **IngressRoute CRDs**:
  ```
  kubectl get ingressroute -n fluxvale-production
  NAME                           AGE
  fluxvale-production-baseline   12m
  
  kubectl get ingressroute -n fluxvale-staging
  NAME                        AGE
  fluxvale-staging-baseline   12m
  ```
- **Idempotency**: Re-running the `traefik_routing` role results in `changed=1` only for `helm upgrade` (expected Helm behavior); all other tasks including `socat` services and IngressRoute CRDs show `ok` or `skipped`.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-19
- **Closed at:** 2026-05-20
- **Merged via:** PR #49
- **Outcome:** Configured Traefik with staging/production entrypoints via Helm upgrade; replaced iptables REDIRECT approach with `socat` systemd port-forwarding services due to kube-router incompatibilities; applied baseline IngressRoute CRDs for `fluxvale-production` and `fluxvale-staging`; validated live on Netcup server. Post-review fixes: corrected HostRegexp syntax to Traefik v3 standard (`HostRegexp(\`.*\`)`); removed create-only guard on IngressRoute tasks so manifest edits apply on re-run; removed `tls`/`certResolver` from baseline routes to avoid premature Let's Encrypt certificate requests before cert-manager is configured.
