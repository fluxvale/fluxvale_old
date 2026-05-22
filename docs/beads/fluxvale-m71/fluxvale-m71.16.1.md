# beads Task: m71.16.1 — Phoenix CI Docker Image

## Goal

Add a multi-stage Dockerfile for `apps/platform`, generate Phoenix release files, and create a GitHub Actions workflow to build the Phoenix Docker image.

**Out of scope (deferred):**
- Publishing Docker images to GHCR (will be added when deployment automation is ready)
- Deployment automation that updates `infra/flux/staging/` or `infra/flux/production/` kustomization files (tracked in `fluxvale-76p`)

## Context

This is the first half of the original Task 2.9a (m71.16), split because the work is app-specific and reviewable in smaller chunks. The React image build (m71.16.2) depends on this task because the Docker CI workflow structure is established here.

**Current state:**
- No Dockerfile for Phoenix
- No `rel/` directory — `mix phx.gen.release` has not been run
- Existing CI runs compile, lint, test via `.github/workflows/platform-ci.yml`
- No Docker image build or GHCR push logic exists

## Decisions

- **Multi-stage Dockerfile**:
  - Builder stage: `elixir:1.19.5-otp-27` (official Docker Hub image matching mise.toml: Elixir 1.19.5 on Erlang/OTP 27). Build dependencies: `build-essential`, `git`, `curl`, `make`, `libssl-dev`, `pkg-config`.
  - Runtime stage: `debian:bookworm-slim` with `openssl`, `libstdc++6`, `locales` — minimal, no build tools
  - Release artifact copied from builder to runtime
  - Run as non-root numeric UID `1000:1000` for security and Kubernetes compatibility
  - Entrypoint: `bin/server` (sets `PHX_SERVER=true` and runs `bin/flux_vale start`)
- **Generate release files first**: Run `mix phx.gen.release` in `apps/platform` to create `rel/overlays/bin/server` and related files. The Dockerfile references `rel/` for the release build.
- **Image tags**:
  - `ghcr.io/fluxvale/fluxvale-platform:<sha>` — for build verification (not pushed)
- **Build context**: The Dockerfile lives at `apps/platform/Dockerfile` and the build context is `apps/platform/` (not the monorepo root). This keeps the build lean and avoids copying the entire repo.
- **One workflow per app**: The build workflow lives at `.github/workflows/platform-build.yml` and only handles the Phoenix image. A separate workflow (`.github/workflows/web-build.yml`) will be added in m71.16.2 for the React image.
- **Build only, no publish**: The workflow builds the image on both PR and main push but never pushes to GHCR. Publishing will be added in a future task when deployment automation is ready.
- **No live server execution**: This task is purely CI and Dockerfile changes.

## References

- Parent: `fluxvale-m71.16` (superseded)
- Sibling: `fluxvale-m71.16.2` (React CI Docker Image — depends on this task)
- Deferred work:
  - `fluxvale-cl2` — Publish Platform Docker Image to GHCR
  - `fluxvale-3e0` — Publish Web Docker Image to GHCR
  - `fluxvale-76p` — Staging/Production Deployment Automation via FluxCD
- Preceded by: `fluxvale-m71.15` (PostgreSQL Clusters)
- Blocks: `fluxvale-m71.16.2`
- Phoenix releases: https://hexdocs.pm/phoenix/releases.html
- GHCR: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry

## Validation

- [x] `docker build -t fluxvale-platform apps/platform` succeeds locally
- [x] Container starts and listens on :::4000
- [x] GitHub Actions workflow builds image on PR (verified in PR #74)
- [x] Existing platform CI (lint, test, dialyzer) continues to pass

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-22
- **Closed at:** 2026-05-22
- **Merged via:** PR #74 (pending engineer approval)
- **Outcome:** Multi-stage Dockerfile for Phoenix, release files, and Docker build workflow implemented. GHCR publishing and deployment automation deferred to future tasks.
