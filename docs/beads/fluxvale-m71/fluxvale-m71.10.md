# beads Task: m71.10 — Traefik Helm

## Goal
Create an Ansible role (`infra/ansible/roles/traefik/`) that installs the Traefik ingress controller via Helm on the k3s cluster in the `platform` namespace, configured with NodePort services on ports 80/443.

## Context
This is Task 2.4a of the Server Provisioning epic (m71). It follows FluxCD operator installation (m71.8) and precedes cert-manager (m71.12) and CloudNativePG (m71.14). Traefik must be running before we can configure IngressRoutes (m71.11) and before any apps can receive traffic.

Key considerations:
- k3s was installed with `--disable traefik` (m71.5), so no ingress controller is currently running.
- kubeconfig is available at `/root/.kube/config` on the server.
- The `platform` namespace already exists (created by the `namespaces` role in m71.5).
- This is a bare-metal single-node cluster (Netcup RS 2000 G12), so there is no cloud LoadBalancer. NodePort is the correct service type.
- Existing Helm values files exist at `infra/helm/traefik/values-kind.yaml` (local dev) and `infra/helm/traefik/values-cloud.yaml` (cloud LB). Neither is suitable for bare metal.
- The next task (m71.11) will handle IngressRoute configuration and port binding/forwarding from host 80/443 to the NodePorts.

## Decisions

- **Separate role**: Create `infra/ansible/roles/traefik/` following the pattern of m71.1–m71.8 (tasks, defaults, handlers).
- **Install Helm CLI**: Download and install the official Helm binary to `/usr/local/bin/helm` on the server, since it is not pre-installed with k3s. Pin to a stable version for reproducibility.
- **Helm chart via CLI**: Use `helm install/upgrade` commands via Ansible `shell`/`command` modules, following the existing pattern (fluxcd, k3s roles). This avoids needing the `kubernetes.core` collection on the control node.
- **New values file for bare metal**: Create `infra/helm/traefik/values-baremetal.yaml` with:
  - `service.type: NodePort`
  - `ports.web.port: 80`, `nodePort: 32080`
  - `ports.websecure.port: 443`, `nodePort: 32443`
  - `deployment.replicas: 1` (single-node cluster)
  - `logs.general.level: WARN`, `logs.access.enabled: true`
  - `metrics.prometheus.enabled: true`
  - No root/privileged security contexts (production-safe)
  - No `api.insecure=true`
- **Pinned versions**: Pin both Helm client version and Traefik chart version in `defaults/main.yml`.
- **Add Helm repository**: Use `helm repo add traefik https://traefik.github.io/charts` and `helm repo update`.
- **Install into `platform` namespace**: `helm upgrade --install traefik traefik/traefik -n platform`.
- **Idempotency**: Use `helm upgrade --install` for idempotent installs. Check if Helm binary already exists with the correct version before downloading.
- **Verification**: After install, wait for Traefik deployment to be available (`kubectl wait`), verify pods are Running (`kubectl get pods -n platform`), and confirm the Service has NodePort configured (`kubectl get svc -n platform`).
- **Enable in bootstrap.yml**: Uncomment/add the `traefik` role in `playbooks/bootstrap.yml`.
- **Multi-region DNS architecture confirmed**: For the single-node launch, `*.fluxvale.app` wildcard → Netcup IP is sufficient. When scaling to multiple regions, per-app A records (e.g., `myapp.fluxvale.app` → region IP) will be created dynamically by the platform API via the Cloudflare API. Each region runs its own Traefik + cert-manager independently. No central edge proxy needed. This design decision was confirmed 2026-05-19 and does not affect the scope of this task.

## References
- Parent epic: `fluxvale-m71`
- Depends on: `fluxvale-m71.8` (FluxCD operator)
- Blocks: `fluxvale-m71.11` (Traefik IngressRoute), `fluxvale-m71.12` (cert-manager), `fluxvale-m71.14` (CloudNativePG), `fluxvale-jfr` (Grafana Alloy)
- Traefik Helm chart docs: https://github.com/traefik/traefik-helm-chart
- Existing values files: `infra/helm/traefik/values-kind.yaml`, `infra/helm/traefik/values-cloud.yaml`
- Existing roles pattern: `infra/ansible/roles/fluxcd/`, `infra/ansible/roles/k3s/`

## Validation

Executed on live Netcup server (159.195.151.119) on 2026-05-19:

- **Helm CLI:**
  ```
  helm version --short
  v3.17.2+g.v3.17.2
  ```
- **Traefik Helm release:**
  ```
  helm list -n platform
  NAME    NAMESPACE  REVISION  STATUS    CHART           APP VERSION
  traefik platform   1         deployed  traefik-35.2.0  v3.3.6
  ```
- **Traefik pods (platform namespace):**
  ```
  NAME                       READY   STATUS    RESTARTS   AGE
  traefik-57fcb5f76f-2br2d   1/1     Running   0          32s
  ```
- **Traefik Service:**
  ```
  NAME      TYPE       CLUSTER-IP      EXTERNAL-IP   PORT(S)
  traefik   NodePort   10.43.164.130   <none>        80:32080/TCP,443:32443/TCP
  ```
- **All acceptance criteria met:**
  - ✅ Traefik Helm release installed in `platform` namespace
  - ✅ Traefik pod Running/Ready (1/1)
  - ✅ Traefik Service has NodePort configured on ports 80/443 (32080/32443)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-19
- **Closed at:** 2026-05-19
- **Merged via:** PR #48
- **Outcome:** Created `infra/ansible/roles/traefik/` with idempotent installation of Traefik v3.3.6 via Helm chart v35.2.0 on the Netcup k3s cluster. Helm CLI v3.17.2 installed. Traefik running in `platform` namespace with NodePort services on 32080/32443. Added `values-baremetal.yaml` for bare-metal single-node clusters. Integrated into `playbooks/bootstrap.yml`.
