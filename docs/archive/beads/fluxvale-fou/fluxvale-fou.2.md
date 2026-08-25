## Goal

Migrate cert-manager from manual Helm to FluxCD-managed HelmRelease.

## Context

Child 2 of the "Migrate infra Helm releases to FluxCD GitOps" epic (fluxvale-fou). cert-manager is currently installed via manual `helm install/upgrade` in the `platform` namespace on the Nuremberg server.

**Risk level:** Medium (TLS cert renewal)



## Decisions

- Pull current live values via `helm get values cert-manager -n platform` before creating manifests
- Create `HelmRepository` pointing to https://charts.jetstack.io
- Create `HelmRelease` referencing chart `cert-manager` with values from `infra/helm/cert-manager/`
- Store full values in `infra/helm/cert-manager/values.yaml`, referenced via `valuesFrom` in the HelmRelease
- Live server execution required — applying the HelmRelease triggers FluxCD to reconcile

## Validation

- `helm list -n platform` shows the release still deployed after FluxCD adoption
- FluxCD reports the HelmRelease as Ready: `kubectl get helmrelease cert-manager -n platform`
- Service still functions normally (no disruption)

## References

- Parent epic: fluxvale-fou
- Server: nuremberg-01 (159.195.151.119)
- Chart repo: https://charts.jetstack.io

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-25
- **Closed at:** 2026-06-25
- **Merged via:** PR #217
- **Outcome:** cert-manager migrated to FluxCD HelmRelease. Values synced from live server (security contexts, seccompProfile, single replicas).
