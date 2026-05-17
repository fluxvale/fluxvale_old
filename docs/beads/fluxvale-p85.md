# fluxvale-p85: Restructure Server Provisioning Epic into Reviewable Child Issues

## Goal

Split the monolithic Server Provisioning epic (`fluxvale-m71`) into small, independent, reviewable beads issues so that each PR is ~25–40 lines and can be reviewed in isolation.

## Context

The original epic contained 7 coarse-grained tasks (2.1 through 2.9), each trying to do too much in a single PR. For example:

- **Task 2.1** covered SSH hardening, k3s prerequisites, UFW, and fail2ban in one Ansible role.
- **Task 2.2** covered k3s install, namespace scaffolding, and kubeconfig retrieval in one shot.
- **Tasks 2.3–2.6** each bundled a Helm install with its configuration.
- **Task 2.9** combined CI image building with GitOps deployment.

This violated the project's "smallest amount of work possible" rule and made review difficult.

## Decisions

1. **Closed the 7 oversized issues** (`k7d`, `v5n`, `deb`, `j7w`, `5au`, `17d`, `0ag`) with `reason="Superseded by granular issues..."` so the history is preserved.

2. **Created 16 new child issues** under `fluxvale-m71`, splitting each layer into:
   - **Infra setup** (Ansible role or Helm install)
   - **Configuration** (routing rules, CRDs, GitOps resources)

3. **Wired dependencies** so each layer waits for the previous:
   - Layer 0 (2.1a–d): SSH, prerequisites, UFW, fail2ban — all independent, ready now
   - Layer 1 (2.2a): k3s install — blocked by all of Layer 0
   - Layer 2 (2.2b–c, 2.3a): namespaces, kubeconfig, FluxCD operator — blocked by k3s install
   - Layer 3 (2.3b, 2.4a, 2.5a, 2.6a): FluxCD GitOps, Traefik, cert-manager, CNPG — blocked by Layer 2
   - Layer 4 (2.4b, 2.5b, 2.6b): Traefik routing, ClusterIssuer, PostgreSQL clusters — blocked by Layer 3
   - Layer 5 (2.9a): CI Docker images — blocked by all of Layer 4
   - Layer 6 (2.9b): GitOps Kustomization — blocked by CI images

4. **Updated `fluxvale-jfr`** (Grafana Alloy) to depend on `m71.5` (k3s install) instead of the closed `v5n`.

5. **Left 2.7 (Grafana Alloy) and 2.8 (DNS) unsplit** — both are already appropriately sized.

## Reference

- Parent epic: `fluxvale-m71`
- Closed issues: `fluxvale-k7d`, `fluxvale-v5n`, `fluxvale-deb`, `fluxvale-j7w`, `fluxvale-5au`, `fluxvale-17d`, `fluxvale-0ag`
- New child issues: `m71.4`, `m71.1`, `m71.2`, `m71.3`, `m71.5`, `m71.6`, `m71.7`, `m71.8`, `m71.9`, `m71.10`, `m71.11`, `m71.12`, `m71.13`, `m71.14`, `m71.15`, `m71.16`, `m71.17`
- Updated dependency: `fluxvale-jfr` now blocks on `m71.5`
