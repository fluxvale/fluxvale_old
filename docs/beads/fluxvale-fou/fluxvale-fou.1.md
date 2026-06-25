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

- **Status:** Implemented — ready for review
- **Claimed at:** 2026-06-25

### Implemented Changes

1. **`infra/helm/traefik/values-baremetal.yaml`** — synced with live server values (`logs.access`/`logs.general` key format), added `allowCrossNamespace: true` on `kubernetesCRD` provider
2. **`infra/flux/base/helm/traefik-helmrepository.yaml`** — HelmRepository pointing to `https://traefik.github.io/charts` in `flux-system` namespace
3. **`infra/flux/base/helm/traefik-helmrelease.yaml`** — HelmRelease for Traefik chart 35.2.0 in `platform` namespace, with inline values (synced from live config + `allowCrossNamespace`)
4. **`infra/flux/base/helm/kustomization.yaml`** — kustomization for the helm manifests
5. **`infra/flux/kustomization.yaml`** — added `base/helm` to root resources

### How It Works

When merged, FluxCD's kustomize-controller applies the HelmRepository and HelmRelease manifests. The helm-controller sees the HelmRelease, finds the existing `traefik` release in `platform`, and adopts it. On first reconcile, it upgrades Traefik with the new values (adding `allowCrossNamespace: true`). Future values changes deploy automatically via GitOps.
