# beads Epic: fou — Migrate infra Helm releases to FluxCD GitOps

## Goal

Migrate all 5 manual Helm releases (traefik, cert-manager, cloudnative-pg, authentik, reflector) to FluxCD-managed HelmReleases, so infrastructure config changes deploy automatically via GitOps.

## Context

All infrastructure services are currently installed via manual `helm install/upgrade` on the Nuremberg server. The repo has values files (`infra/helm/`), but nothing applies them automatically. Config changes like Traefik's `allowCrossNamespace` flag (j24.1) never reach the server without manual SSH intervention.

FluxCD HelmRelease CRDs are already installed in the cluster. Each service gets a `HelmRepository` (chart source) + `HelmRelease` (chart + values) manifest. FluxCD adopts the existing release and auto-upgrades on future repo changes.

## Decisions

- **Supersedes fluxvale-52m** — the Traefik `allowCrossNamespace` helm upgrade is absorbed as child .1.
- **Values storage:** Each chart's values stay in `infra/helm/<service>/values.yaml`, referenced by the HelmRelease via `valuesFrom`. Keeps existing directory structure and makes diffs reviewable.
- **Each child pulls live values** from the server (`helm get values`) before creating manifests, ensuring FluxCD's first reconcile is a no-op.
- **Live server execution required** for each child — applying HelmRelease manifests triggers FluxCD to reconcile.

## Sub-task Breakdown

| Issue | Task | Priority | Risk | Namespace |
|------|------|----------|------|-----------|
| fluxvale-fou.1 | Traefik HelmRelease | P0 | High | platform |
| fluxvale-fou.2 | cert-manager HelmRelease | P1 | Medium | platform |
| fluxvale-fou.3 | cloudnative-pg HelmRelease | P1 | High | platform |
| fluxvale-fou.4 | authentik HelmRelease | P2 | Medium | identity |
| fluxvale-fou.5 | reflector HelmRelease | P2 | Low | platform |

## Current Helm Inventory

| Service | Namespace | Chart | Version | Repo URL |
|---------|-----------|-------|---------|----------|
| traefik | platform | traefik | 35.2.0 | https://traefik.github.io/charts |
| cert-manager | platform | cert-manager | v1.17.2 | https://charts.jetstack.io |
| cloudnative-pg | platform | cloudnative-pg | 0.28.2 | https://cloudnative-pg.github.io/charts |
| authentik | identity | authentik | 2026.5.2 | https://charts.goauthentik.io |
| reflector | platform | reflector | 7.1.288 | https://emberstack.github.io/helm-charts |

## References

- Server: nuremberg-01 (159.195.151.119)
- Helm values: infra/helm/
- FluxCD config: infra/flux/
- Supersedes: fluxvale-52m

## Validation

The epic is complete when:
- [ ] All 5 services have HelmRelease manifests in the repo
- [ ] FluxCD reports all HelmReleases as Ready
- [ ] No service disruption during migration
- [ ] Traefik serves wildcard certs (allowCrossNamespace working)

## Completion

- **Status:** Planning
- **Started at:** 2026-06-25
- **Sub-tasks:** 0/5 complete
