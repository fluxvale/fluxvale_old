# beads Task: 3e0 — Publish Web Docker Image to GHCR

## Goal
Add GHCR push logic to the web Docker image build workflow so that the web image is published on push to `main` (tagged with SHA and `latest`) and on published GitHub Releases (tagged with SHA and release version).

## Context
The platform backend already has a complete publish pipeline (`platform-build.yml` → `platform-publish.yml` triggered by `ci.yml`). The web frontend currently only builds the Docker image in PRs (`web-build.yml`) but never pushes it. This task closes that gap so both apps have identical CI/CD behavior.

Dependency `m71.16.2` (React Dockerfile) is complete — `apps/web/Dockerfile` exists and `web-build.yml` already verifies it during CI.

## Decisions

- **Follow platform pattern exactly**: Reuse the same workflow structure, actions versions, and tagging strategy as `platform-publish.yml` to keep the two apps consistent.
- **Image name**: `ghcr.io/fluxvale/fluxvale-web` (matching `WEB_IMAGE` in `web-build.yml`).
- **Trigger events**:
  - `workflow_call` from `ci.yml` on push to `main`
  - `release: types: [published]` directly on the publish workflow
  - Guard: `!github.event.release.draft && !github.event.release.prerelease`
- **Tags** (via `docker/metadata-action@v5`):
  - `type=sha,format=long`
  - `type=raw,value=latest,enable={{is_default_branch}}`
  - `type=semver,pattern={{version}}`
- **Permissions**: `packages: write` required on the publish job; `contents: read` on the workflow.
- **ci.yml updates**:
  - Add `web-publish` job that runs on `push` to `main` when web files change.
  - Add `web-publish.yml` to the `web` path filter so changes to the publish workflow itself trigger CI.
  - Include `web-publish` in the `ci-complete` needs list and result checks.

## References
- Parent issue: fluxvale-3e0
- Platform publish workflow: `.github/workflows/platform-publish.yml`
- Web build workflow: `.github/workflows/web-build.yml`
- CI orchestrator: `.github/workflows/ci.yml`
- Web Dockerfile: `apps/web/Dockerfile`

## Validation

- [x] `web-publish.yml` syntax is valid (checked with Python `yaml.safe_load`).
- [x] `ci.yml` syntax is valid and the `ci-complete` job references `web-publish` correctly.
- [ ] On a push to `main`, the `web-publish` job appears in the Actions UI and attempts to log in to GHCR and push tags `sha-<long>` and `latest`.
- [ ] On a published release, the `web-publish` job appears and pushes the semver tag.
- [ ] Draft and prerelease releases do **not** trigger the publish job.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-22
- **Closed at:** 2026-05-22
- **Merged via:** PR #77
- **Outcome:** Created `web-publish.yml` and updated `ci.yml` to publish `ghcr.io/fluxvale/fluxvale-web` on push to `main` (SHA + latest) and on published releases (SHA + semver). 
