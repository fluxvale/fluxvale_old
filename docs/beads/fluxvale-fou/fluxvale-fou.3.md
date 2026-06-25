## Goal

Migrate cloudnative-pg from manual Helm to FluxCD-managed HelmRelease.

## Context

Child 3 of the "Migrate infra Helm releases to FluxCD GitOps" epic (fluxvale-fou). cloudnative-pg is currently installed via manual `helm install/upgrade` in the `platform` namespace on the Nuremberg server.

**Risk level:** High (database operator)



## Decisions

- Pull current live values via `helm get values cloudnative-pg -n platform` before creating manifests
- Create `HelmRepository` pointing to https://cloudnative-pg.github.io/charts
- Create `HelmRelease` referencing chart `cloudnative-pg` with values from `infra/helm/cloudnative-pg/`
- Store full values in `infra/helm/cloudnative-pg/values.yaml`, referenced via `valuesFrom` in the HelmRelease
- Live server execution required — applying the HelmRelease triggers FluxCD to reconcile

## Validation

- `helm list -n platform` shows the release still deployed after FluxCD adoption
- FluxCD reports the HelmRelease as Ready: `kubectl get helmrelease cloudnative-pg -n platform`
- Service still functions normally (no disruption)

## References

- Parent epic: fluxvale-fou
- Server: nuremberg-01 (159.195.151.119)
- Chart repo: https://cloudnative-pg.github.io/charts

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-25
- **Closed at:** 2026-06-25
- **Merged via:** PR #218
- **Outcome:** cloudnative-pg migrated to FluxCD HelmRelease. Uses chart defaults (no custom values on live server).
