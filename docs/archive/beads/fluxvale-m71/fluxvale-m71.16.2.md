# beads Task: m71.16.2 — React CI Docker Image

## Goal

Add a multi-stage Dockerfile for `apps/web` and a GitHub Actions workflow to build the React SPA Docker image.

**Out of scope (deferred):**
- Publishing Docker images to GHCR (tracked in `fluxvale-3e0`)
- Deployment automation (tracked in `fluxvale-76p`)

## Context

This is the second half of the original Task 2.9a (m71.16), split because the work is app-specific. This task depends on `fluxvale-m71.16.1` because the Docker CI workflow structure is established there.

**Current state:**
- No Dockerfile for the React app
- Existing CI runs lint, typecheck, test, build via `.github/workflows/web-ci.yml`
- The web app builds to `apps/web/dist/` via Vite
- No Docker image build logic exists

## Decisions

- **Multi-stage Dockerfile**:
  - Builder stage: `node:24-alpine` (or `node:24-slim`) runs `npm ci && npm run build`
  - Runtime stage: `nginx:alpine` serves the `dist/` folder
  - Nginx config: SPA routing fallback — any 404 serves `index.html` so React Router handles client-side routing
- **Image tags**:
  - `ghcr.io/fluxvale/fluxvale-web:<sha>` — for build verification (not pushed)
- **Build context**: The Dockerfile lives at `apps/web/Dockerfile` and the build context is `apps/web/`.
- **Nginx SPA config**: A custom `nginx.conf` will be included in the runtime stage to handle the SPA routing fallback. It can be embedded in the Dockerfile via a `COPY` of a small config file, or an inline `RUN echo ...` to create the config.
- **One workflow per app**: The build workflow lives at `.github/workflows/web-build.yml` and only handles the React image.
- **Build only, no publish**: The workflow builds the image on both PR and main push but never pushes to GHCR. Publishing will be added in `fluxvale-3e0`.
- **No live server execution**: This task is purely CI and Dockerfile changes.

## References

- Parent: `fluxvale-m71.16` (superseded)
- Sibling/depends on: `fluxvale-m71.16.1` (Phoenix CI Docker Image — establishes workflow pattern)
- Deferred work:
  - `fluxvale-3e0` — Publish Web Docker Image to GHCR
  - `fluxvale-cl2` — Publish Platform Docker Image to GHCR
  - `fluxvale-76p` — Staging/Production Deployment Automation via FluxCD
- Preceded by: `fluxvale-m71.16.1`
- Blocks: `fluxvale-3e0`

## Validation

- [x] `docker build -t fluxvale-web apps/web` succeeds locally
- [x] Container serves the built SPA and React Router works on direct URL access (verified with curl on `/` and `/some/react/route`, both return 200)
- [x] GitHub Actions workflow added (`.github/workflows/web-build.yml`) — will be verified on PR
- [x] Existing web CI (lint, typecheck, test, build) continues to pass (206 tests passing)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-22
- **Closed at:** 2026-05-22
- **Merged via:** PR #76
- **Outcome:** Multi-stage Dockerfile for React SPA (node:24-alpine builder → nginx:1.27-alpine runtime with SPA routing), Docker build workflow, and CI orchestration implemented. GHCR publishing deferred to fluxvale-3e0.
