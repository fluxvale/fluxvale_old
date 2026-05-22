# beads Task: m71.16 — CI Docker Images (Phoenix + React)

## Goal

Complete the deployment automation for m71.16 by adding GitHub Actions jobs that update FluxCD manifest image tags after images are published to GHCR. Push-to-main triggers staging deployment; GitHub Releases marked as `latest` trigger production deployment.

## Context

The Docker build and publish workflows are already in place (m71.16.1 and m71.16.2 are closed). What's missing is the automated tag-update-and-commit step that bridges image publishing to FluxCD deployment.

- **m71.16.1** (closed) — Phoenix Dockerfile + GHCR publish workflow
- **m71.16.2** (closed) — React Dockerfile + GHCR publish workflow
- **m71.17** (open) — Will create the full FluxCD Kustomization resources, services, ingresses. m71.16 must create the initial manifest structure so the CI has something to update.

## Decisions

- **Create initial flux manifests:** Since m71.17 hasn't created the deployment manifests yet, m71.16 will create minimal `kustomization.yaml` files in `infra/flux/staging/` and `infra/flux/production/` with image tag placeholders. m71.17 can layer additional resources (deployments, services, ingresses) on top.
- **Use kustomize `images` field:** The `kustomization.yaml` will define `images:` entries for `ghcr.io/fluxvale/fluxvale-platform` and `ghcr.io/fluxvale/fluxvale-web`. The CI will use `yq` to update the `newTag` values.
- **Staging tag strategy:** On push to main, update tags to the full commit SHA (`type=sha,format=long`). This matches the existing publish workflow tags.
- **Production tag strategy:** On GitHub Release (marked as latest, not draft/prerelease), update tags to the release semantic version (e.g. `v1.2.3`). This matches the semver pattern in the publish workflow.
- **Raw git tag push safety:** The production deploy job will only trigger on `release: types: [published]` and explicitly check `!github.event.release.draft && !github.event.release.prerelease`. Raw `git tag` pushes do not emit `release` events, so they are naturally excluded.
- **Rollback strategy:** Rollback is achieved by reverting the commit that updated the image tags and creating a new patch release (e.g. `v1.2.4` after reverting `v1.2.3`). FluxCD will reconcile the reverted tags.
- **Bot commit identity:** Use `github-actions[bot]` for commits that update image tags, with a clear commit message like `deploy(staging): update platform image to sha-abc123`.
- **Write permissions:** The `deploy-staging` job needs `contents: write` to commit back to main. The `deploy-production` job also needs `contents: write`.

## Validation

- [x] `ci.yml` contains a `deploy-staging` job that runs after publish on push to main
- [x] `deploy-staging` updates `infra/flux/staging/kustomization.yaml` image tags to commit SHA
- [x] `deploy-staging` commits the change back to `main`
- [x] `deploy-production` updates `infra/flux/production/kustomization.yaml` image tags to release version
- [x] `deploy-production` commits the change back to `main`
- [x] Raw git tag push does NOT trigger production deployment
- [x] `infra/flux/staging/kustomization.yaml` and `infra/flux/production/kustomization.yaml` exist with valid structure
- [x] All CI checks pass

## Completion

- **Status:** Ready for Review
- **Claimed at:** 2026-05-22
- **Closed at:** 
- **Merged via:** PR #78
- **Outcome:** Added automated staging and production deployment jobs that update FluxCD kustomization image tags after GHCR image publish.
