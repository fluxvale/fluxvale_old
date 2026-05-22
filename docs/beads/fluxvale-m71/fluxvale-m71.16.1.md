# beads Task: m71.16.1 — Phoenix CI Docker Image

## Goal

Add a multi-stage Dockerfile for `apps/platform`, a GitHub Actions workflow job to build and push the Phoenix image to GHCR, and the shared deployment automation that updates `infra/flux/staging/` (on main push) and `infra/flux/production/` (on GitHub Release marked latest) with the new image tag.

## Context

This is the first half of the original Task 2.9a (m71.16), split because the work is app-specific and reviewable in smaller chunks. The React image build (m71.16.2) depends on this task because the shared deployment automation (committing image tag updates to `main`) is implemented here.

**Current state:**
- No Dockerfile for Phoenix
- No `rel/` directory — `mix phx.gen.release` has not been run
- Existing CI runs compile, lint, test via `.github/workflows/platform-ci.yml`
- No Docker image build or GHCR push logic exists
- `infra/flux/` is the FluxCD sync path but contains no app kustomizations yet (those are created in m71.17)

## Decisions

- **Multi-stage Dockerfile**:
  - Builder stage: `elixir:1.19.5-otp-27` (official Docker Hub image matching mise.toml: Elixir 1.19.5 on Erlang/OTP 27). Build dependencies: `build-essential`, `git`, `curl`, `make`, `libssl-dev`, `pkg-config`.
  - Runtime stage: `debian:bookworm-slim` with `openssl`, `libstdc++6`, `locales` — minimal, no build tools
  - Release artifact copied from builder to runtime
  - Run as non-root user (`fluxvale`) for security
  - Entrypoint: `bin/server` (sets `PHX_SERVER=true` and runs `bin/flux_vale start`)
- **Generate release files first**: Run `mix phx.gen.release` in `apps/platform` to create `rel/overlays/bin/server` and related files. The Dockerfile will reference `rel/` for the release build.
- **Image tags**:
  - `ghcr.io/fluxvale/fluxvale-platform:<sha>` — primary, immutable
  - `ghcr.io/fluxvale/fluxvale-platform:latest` — floating, updated on every build
  - `ghcr.io/fluxvale/fluxvale-platform:staging` — updated on main push
  - `ghcr.io/fluxvale/fluxvale-platform:production` — updated on latest release
- **Build context**: The Dockerfile lives at `apps/platform/Dockerfile` and the build context is `apps/platform/` (not the monorepo root). This keeps the build lean and avoids copying the entire repo.
- **GHCR authentication**: Use `GITHUB_TOKEN` with `packages: write` permission. No additional secrets.
- **Deployment automation**:
  - A `deploy` job in the workflow updates `infra/flux/staging/kustomization.yaml` on `main` push
  - A `deploy` job updates `infra/flux/production/kustomization.yaml` on GitHub Release (not raw tag push)
  - The job checks out the repo, modifies the image tag field, commits, and pushes back to `main`
  - Uses `GITHUB_TOKEN` with `contents: write` permission
- **Staging trigger**: `github.ref == 'refs/heads/main'`
- **Production trigger**: `github.event_name == 'release' && github.event.release.prerelease == false && github.event.release.draft == false`
- **Raw tag pushes ignored**: Only release events trigger production — `push` events with `refs/tags/*` are filtered out
- **Rollback**: Revert commit + new patch release triggers a fresh production deploy with the previous good image
- **No live server execution**: This task is purely CI, Dockerfile, and manifest scaffolding changes.

## References

- Parent: `fluxvale-m71.16` (superseded)
- Sibling: `fluxvale-m71.16.2` (React CI Docker Image — depends on this task)
- Preceded by: `fluxvale-m71.15` (PostgreSQL Clusters)
- Blocks: `fluxvale-m71.16.2`, `fluxvale-m71.17` (GitOps Kustomization)
- Phoenix releases: https://hexdocs.pm/phoenix/releases.html
- GHCR: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry

## Validation

- [ ] `docker build -t fluxvale-platform apps/platform` succeeds locally
- [ ] Container starts and responds to HTTP requests (`curl http://localhost:4000/health` or similar)
- [ ] GitHub Actions workflow builds and pushes image on PR (with a test tag, not staging/production)
- [ ] Push to `main` updates `infra/flux/staging/kustomization.yaml` with the new SHA tag
- [ ] GitHub Release updates `infra/flux/production/kustomization.yaml` with the new SHA tag
- [ ] Raw tag push does **not** trigger production deployment
- [ ] Existing platform CI (lint, test, dialyzer) continues to pass

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-22
- **Closed at:** (pending)
- **Merged via:** (pending)
- **Outcome:** (pending)
