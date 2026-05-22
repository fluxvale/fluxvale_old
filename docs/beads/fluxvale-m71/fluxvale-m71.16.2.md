# beads Task: m71.16.2 — React CI Docker Image

## Goal

Add a multi-stage Dockerfile for `apps/web` and a GitHub Actions workflow job to build and push the React SPA image to GHCR. The deployment automation (updating `infra/flux/staging/` and `infra/flux/production/`) is handled by the sibling Phoenix task (`fluxvale-m71.16.1`).

## Context

This is the second half of the original Task 2.9a (m71.16), split because the work is app-specific. This task depends on `fluxvale-m71.16.1` because the shared deployment automation (committing image tag updates to `main`) is implemented there.

**Current state:**
- No Dockerfile for the React app
- Existing CI runs lint, typecheck, test, build via `.github/workflows/web-ci.yml`
- The web app builds to `apps/web/dist/` via Vite
- No Docker image build or GHCR push logic exists

## Decisions

- **Multi-stage Dockerfile**:
  - Builder stage: `node:24-alpine` (or `node:24-slim`) runs `npm ci && npm run build`
  - Runtime stage: `nginx:alpine` serves the `dist/` folder
  - Nginx config: SPA routing fallback — any 404 serves `index.html` so React Router handles client-side routing
- **Image tags**:
  - `ghcr.io/fluxvale/fluxvale-web:<sha>` — primary, immutable
  - `ghcr.io/fluxvale/fluxvale-web:latest` — floating
  - `ghcr.io/fluxvale/fluxvale-web:staging` — updated by m71.16.1 deploy job on main push
  - `ghcr.io/fluxvale/fluxvale-web:production` — updated by m71.16.1 deploy job on latest release
- **Build context**: The Dockerfile lives at `apps/web/Dockerfile` and the build context is `apps/web/`.
- **Nginx SPA config**: A custom `nginx.conf` will be included in the runtime stage to handle the SPA routing fallback. It can be embedded in the Dockerfile via a `COPY` of a small config file, or an inline `RUN echo ...` to create the config.
- **No live server execution**: This task is purely CI and Dockerfile changes.

## References

- Parent: `fluxvale-m71.16` (superseded)
- Sibling/depends on: `fluxvale-m71.16.1` (Phoenix CI Docker Image — contains deploy automation)
- Preceded by: `fluxvale-m71.16.1`
- Blocks: `fluxvale-m71.17` (GitOps Kustomization)

## Validation

- [ ] `docker build -t fluxvale-web apps/web` succeeds locally
- [ ] Container serves the built SPA and React Router works on direct URL access
- [ ] GitHub Actions workflow builds and pushes image alongside the Phoenix image
- [ ] Existing web CI (lint, typecheck, test, build) continues to pass

## Completion

- **Status:** Open
- **Claimed at:** (pending)
- **Closed at:** (pending)
- **Merged via:** (pending)
- **Outcome:** (pending)
