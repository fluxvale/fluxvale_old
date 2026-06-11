# beads Task: nmb — Fix logout button: pass VITE_AUTHENTIK_BASE_URL as Docker build arg

## Goal
Make the Authentik base URL configurable at Docker image build time so logout works in staging/production instead of always defaulting to `http://localhost:9000`.

## Context
Part of the Authentik OIDC epic (fluxvale-0vj). The logout flow redirects users to Authentik's end-session endpoint. The URL is constructed from `VITE_AUTHENTIK_BASE_URL`, which defaults to `http://localhost:9000` and gets baked into the JS bundle at Vite build time. The Dockerfile and CI workflows don't pass this variable, so production images will always use the localhost default.

## Decisions
- **Docker ARG**: Add `VITE_AUTHENTIK_BASE_URL` as a Docker `ARG` in the builder stage so it's available during `npm run build`
- **Default in Dockerfile**: Keep `http://localhost:9000` as the Dockerfile default so local builds still work
- **CI workflows**: Add `build-args` to `docker/build-push-action` in both `web-build.yml` and `web-publish.yml`, reading from GitHub Secrets
- **Secret name**: `VITE_AUTHENTIK_BASE_URL` — a single secret for both build and publish workflows
- **CI build step**: The `npm run build` step in `web-ci.yml` does NOT need changes because it only validates the build succeeds (not deployed)

## References
- `apps/web/Dockerfile`
- `apps/web/src/api/auth-config.ts`
- `.github/workflows/web-build.yml`
- `.github/workflows/web-publish.yml`
- Parent epic: fluxvale-0vj

## Validation
- `docker build --build-arg VITE_AUTHENTIK_BASE_URL=https://auth.example.com -t test apps/web/` succeeds
- Built JS bundle contains the correct URL instead of `http://localhost:9000`
- All existing tests pass (`npm run ci`)
- No coverage regression

## Completion
- **Status:** Closed
- **Claimed at:** 2026-06-11
- **Closed at:** 2026-06-11
- **Merged via:** PR #137
- **Outcome:** Added `VITE_AUTHENTIK_BASE_URL` as a Docker build arg with CI secret passthrough and empty-secret fallback, ensuring logout works in all environments.
