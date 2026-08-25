# beads Task: leo — Setup FluxCD ImageUpdateAutomation for trunk-based deployment

## Goal
Install FluxCD image-reflector-controller and image-automation-controller on the k3s cluster, and configure ImageRepository, ImagePolicy, and ImageUpdateAutomation resources so that new `latest` images published to GHCR are automatically deployed to staging and production without CI commits or manual intervention.

## Context
Currently, the `fluxvale-platform` and `fluxvale-web` deployments in both `fluxvale-staging` and `fluxvale-production` namespaces use the `latest` image tag with `imagePullPolicy: IfNotPresent`. This means:
- New images pushed to GHCR are never pulled because the node caches the old `latest` digest
- FluxCD kustomize-controller sees no Git diff because `latest` never changes in the manifest
- Manual `kubectl rollout restart` is required to deploy new code

This task implements the officially endorsed FluxCD solution for trunk-based deployment: **ImageUpdateAutomation**. The controllers poll GHCR for new digests and auto-commit the resolved digest to the Git repo. FluxCD then sees the diff and rolls out.

This is part of the broader trunk-based deployment initiative (fluxvale-wg2, fluxvale-76p).

## Decisions

- **FluxCD ImageUpdateAutomation over CI commits**: ImageUpdateAutomation is the FluxCD-native solution. It self-heals on failures (retry on registry hiccup, no CI step to fail), works with any GHCR push (not just CI), and keeps the GitOps loop entirely within the cluster.
- **Poll interval: 5 minutes**: Balances fast reaction time with bundling multiple image changes into a single commit when CI publishes both platform and web images within the same window.
- **Tag policy: `latest` with semver-ish fallback**: Primary policy tracks `latest` tag. If we later add versioned releases, the same ImageRepository can support additional policies without changing the controller setup.
- **One ImageRepository per app, one ImagePolicy per app**: `fluxvale-platform` and `fluxvale-web` each get their own `ImageRepository` + `ImagePolicy`. This is granular and scales cleanly.
- **One ImageUpdateAutomation per overlay**: `staging` and `production` each get their own `ImageUpdateAutomation` targeting their respective `kustomization.yaml`. This keeps commits scoped and avoids cross-environment contamination.
- **Write access via deploy key**: The existing read-only deploy key must be upgraded (or a new write key added) so the image-automation-controller can commit back to the repo.
- **No PRs**: ImageUpdateAutomation commits directly to `main` by default. This matches trunk-based deployment.

## References
- Parent epic: fluxvale-wg2 (trunk-based development)
- Related task: fluxvale-76p (deployment automation, alternative approach)
- FluxCD image automation docs: https://fluxcd.io/flux/components/image/
- Existing FluxCD setup: `infra/ansible/roles/fluxcd/` (m71.9)
- Existing manifests: `infra/flux/` (m71.17)

## Validation

- [ ] `flux check` shows all controllers healthy including `image-reflector-controller` and `image-automation-controller`
- [ ] `kubectl get imagepolicies.imagetoolkit.fluxcd.io -n flux-system` shows policies with `LatestImage` field populated
- [ ] `kubectl get imagerepositories.imagetoolkit.fluxcd.io -n flux-system` shows `LastScanResult` as successful
- [ ] Pushing a new `latest` image to GHCR triggers an auto-commit within the poll interval
- [ ] The commit updates the correct `kustomization.yaml` file(s)
- [ ] FluxCD kustomize-controller syncs the new manifests and pods restart
- [ ] Running pods show the new image digest

## Implementation

### Ansible role (`infra/ansible/roles/fluxcd/`)
- Added `image-reflector-controller` and `image-automation-controller` to `fluxcd_components` in `defaults/main.yml`
- Updated deploy key instructions in `tasks/main.yml` to indicate **write access** is now required (image-automation-controller commits back to Git)

### FluxCD manifests (`infra/flux/image-automation/`)
- Created `kustomization.yaml` (namespace: flux-system)
- Created `platform-image-repository.yaml` — polls GHCR for `ghcr.io/fluxvale/fluxvale-platform` every 5m
- Created `web-image-repository.yaml` — polls GHCR for `ghcr.io/fluxvale/fluxvale-web` every 5m
- Created `platform-image-policy.yaml` — tracks `latest` tag via alphabetical policy with `^latest$` filter
- Created `web-image-policy.yaml` — same pattern for web image
- Created `staging-image-update-automation.yaml` — commits digest updates to `infra/flux/staging/kustomization.yaml` on `main`
- Created `production-image-update-automation.yaml` — commits digest updates to `infra/flux/production/kustomization.yaml` on `main`

### Overlay updates
- Added `# {"$imagepolicy": "flux-system:<name>"}` markers to `newTag: latest` lines in:
  - `infra/flux/staging/kustomization.yaml`
  - `infra/flux/production/kustomization.yaml`
- Updated root `infra/flux/kustomization.yaml` to include `image-automation` as a resource and clarified the comment

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-27
- **Closed at:** 2026-05-27
- **Merged via:** PR #109
- **Outcome:** FluxCD image-reflector-controller and image-automation-controller installed on the Netcup k3s cluster. ImageRepository, ImagePolicy, and ImageUpdateAutomation resources configured for both `fluxvale-platform` and `fluxvale-web` images, with automatic digest commits to staging and production overlays on `main`. Deploy key upgraded to write access on GitHub. Ansible role updated to include image automation controllers for future cluster boots.
