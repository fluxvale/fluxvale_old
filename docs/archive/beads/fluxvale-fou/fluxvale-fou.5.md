## Goal

Migrate reflector from manual Helm to FluxCD-managed HelmRelease.

## Context

Child 5 of the "Migrate infra Helm releases to FluxCD GitOps" epic (fluxvale-fou). reflector is currently installed via manual `helm install/upgrade` in the `platform` namespace on the Nuremberg server.

**Risk level:** Low (utility — good pattern validation)



## Decisions

- Pull current live values via `helm get values reflector -n platform` before creating manifests
- Create `HelmRepository` pointing to https://emberstack.github.io/helm-charts
- Create `HelmRelease` referencing chart `reflector` with values from `infra/helm/reflector/`
- Store full values in `infra/helm/reflector/values.yaml`, referenced via `valuesFrom` in the HelmRelease
- Live server execution required — applying the HelmRelease triggers FluxCD to reconcile

## Validation

- `helm list -n platform` shows the release still deployed after FluxCD adoption
- FluxCD reports the HelmRelease as Ready: `kubectl get helmrelease reflector -n platform`
- Service still functions normally (no disruption)

## References

- Parent epic: fluxvale-fou
- Server: nuremberg-01 (159.195.151.119)
- Chart repo: https://emberstack.github.io/helm-charts

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-25
- **Closed at:** 2026-06-25
- **Merged via:** PR #220
- **Outcome:** reflector migrated to FluxCD HelmRelease. Upgraded from 7.1.288 to latest 10.0.50 (pre-launch, no breaking-change risk).
