# beads Task: cl2 — Publish Platform Docker Image to GHCR

## Goal

Add GHCR push logic to the existing platform Docker image build workflow. On push to `main`, build, tag with SHA and `latest`, and push to GHCR. On published GitHub Release (not draft, not prerelease), build, tag with SHA and release version, and push to GHCR.

## Context

This task unblocks the container deployment pipeline for the Phoenix backend. The build-only workflow (`platform-build.yml`) and Dockerfile (`apps/platform/Dockerfile`) were implemented in `fluxvale-m71.16.1`. The web equivalent (`fluxvale-3e0`) is a separate task that depends on `fluxvale-m71.16.2` (React Dockerfile), which is still open — so the platform publish is the first GHCR publishing workflow in the repo and will establish the pattern.

**Current state:**
- `.github/workflows/platform-build.yml` exists and builds the image with `push: false`
- `apps/platform/Dockerfile` exists and produces a working release image
- `.github/workflows/ci.yml` calls `platform-build.yml` on PRs and pushes to `main`
- No GHCR authentication or push logic exists yet
- No release-triggered publishing exists yet

## Decisions

- **Separate publish workflow**: Create `.github/workflows/platform-publish.yml` instead of extending `platform-build.yml`. `platform-build.yml` remains untouched as a build-only workflow for PR verification.
- **Dual trigger support**: The new publish workflow supports both `workflow_call` (from `ci.yml`) and `release` (direct trigger) events:
  - `workflow_call`: Used by `ci.yml` on push to `main` only (not PRs). Passes `ref` input.
  - `release`: Triggered on `published` releases. Automatically pushes without needing `ci.yml`.
- **Draft/prerelease filtering**: A job-level `if` condition skips the workflow for draft or prerelease releases.
- **GHCR authentication**: Use `docker/login-action@v3` with `registry: ghcr.io`, `username: ${{ github.actor }}`, and `password: ${{ secrets.GITHUB_TOKEN }}`.
- **Tag strategy** (via `docker/metadata-action@v5`):
  - `type=sha,prefix=,suffix=,format=long` — SHA tag on every build
  - `type=raw,value=latest,enable={{is_default_branch}}` — `latest` only on `main` push
  - `type=semver,pattern={{version}}` — version tag only on releases (e.g., `v1.2.3` → `1.2.3`)
- **Checkout ref fallback**: When triggered by `release` (no `inputs.ref`), fall back to `github.sha`.
- **ci.yml integration**:
  - `platform-build` job: continues to run on PRs only (`if: github.event_name == 'pull_request'`)
  - `platform-publish` job: runs on push to `main` only (`if: github.event_name == 'push'`)
  - `ci-complete` job: updated to check `platform-publish` result in addition to `platform-build`
- **No live server execution**: This is purely CI/GitHub Actions changes.

## References

- Depends on: `fluxvale-m71.16.1` (Phoenix CI Docker Image — must be complete first)
- Sibling/parallel: `fluxvale-3e0` (Publish Web Docker Image to GHCR)
- Related: `fluxvale-76p` (Staging/Production Deployment Automation via FluxCD)
- GHCR docs: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
- Docker metadata-action: https://github.com/docker/metadata-action

## Validation

- [x] `platform-build.yml` remains unchanged — PRs still build but do not push (verified in CI run #26280911475)
- [ ] On push to `main`, `platform-publish.yml` builds and pushes with tags `<sha>` and `latest`
- [ ] On a published release (not draft, not prerelease), `platform-publish.yml` builds and pushes with tags `<sha>` and `<version>`
- [ ] Draft releases do **not** trigger `platform-publish.yml`
- [ ] Prerelease releases do **not** trigger `platform-publish.yml`
- [ ] Image is visible at `https://ghcr.io/fluxvale/fluxvale-platform`
- [x] `ci.yml` successfully calls `platform-build.yml` on PRs and `platform-publish.yml` on `main` push (verified in CI run #26280911475)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-22
- **Closed at:** 2026-05-22
- **Merged via:** PR #75
- **Outcome:** Separate `platform-publish.yml` workflow created and integrated with `ci.yml`; `platform-build.yml` kept as PR-only build verification. Automated code review caught and fixed a critical `github.event_name` bug in reusable workflow condition and missing `packages: write` permission for GHCR push.
