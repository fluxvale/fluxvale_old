## Goal

Migrate traefik from manual Helm to FluxCD-managed HelmRelease.

## Context

Child 1 of the "Migrate infra Helm releases to FluxCD GitOps" epic (fluxvale-fou). traefik is currently installed via manual `helm install/upgrade` in the `platform` namespace on the Nuremberg server.

**Risk level:** High (ingress controller)

Fixes allowCrossNamespace TLS issue from j24.1. Supersedes fluxvale-52m.

## Decisions

- Pull current live values via `helm get values traefik -n platform` before creating manifests
- Create `HelmRepository` pointing to https://traefik.github.io/charts
- Create `HelmRelease` referencing chart `traefik` with values from `infra/helm/traefik/`
- Store full values in `infra/helm/traefik/values.yaml`, referenced via `valuesFrom` in the HelmRelease
- Live server execution required — applying the HelmRelease triggers FluxCD to reconcile

## Validation

- `helm list -n platform` shows the release still deployed after FluxCD adoption
- FluxCD reports the HelmRelease as Ready: `kubectl get helmrelease traefik -n platform`
- Service still functions normally (no disruption)

## References

- Parent epic: fluxvale-fou
- Server: nuremberg-01 (159.195.151.119)
- Chart repo: https://traefik.github.io/charts

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-25
- **Closed at:** 2026-06-25
- **Merged via:** PR #216
- **Outcome:** Traefik migrated to FluxCD HelmRelease with allowCrossNamespace. Values synced from live server. HelmRepository + HelmRelease manifests in infra/flux/base/helm/.
