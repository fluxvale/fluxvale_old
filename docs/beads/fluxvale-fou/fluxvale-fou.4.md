## Goal

Migrate authentik from manual Helm to FluxCD-managed HelmRelease.

## Context

Child 4 of the "Migrate infra Helm releases to FluxCD GitOps" epic (fluxvale-fou). authentik is currently installed via manual `helm install/upgrade` in the `identity` namespace on the Nuremberg server.

**Risk level:** Medium (identity provider)

TF manages brand/config; Helm manages the server.

## Decisions

- Pull current live values via `helm get values authentik -n identity` before creating manifests
- Create `HelmRepository` pointing to https://charts.goauthentik.io
- Create `HelmRelease` referencing chart `authentik` with values from `infra/helm/authentik/`
- Store full values in `infra/helm/authentik/values.yaml`, referenced via `valuesFrom` in the HelmRelease
- Live server execution required — applying the HelmRelease triggers FluxCD to reconcile

## Validation

- `helm list -n identity` shows the release still deployed after FluxCD adoption
- FluxCD reports the HelmRelease as Ready: `kubectl get helmrelease authentik -n identity`
- Service still functions normally (no disruption)

## References

- Parent epic: fluxvale-fou
- Server: nuremberg-01 (159.195.151.119)
- Chart repo: https://charts.goauthentik.io

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-25
- **Closed at:** 2026-06-25
- **Merged via:** PR #219
- **Outcome:** authentik migrated to FluxCD HelmRelease. Sensitive values via valuesFrom from existing K8s Secrets. Non-sensitive values synced from live server.
