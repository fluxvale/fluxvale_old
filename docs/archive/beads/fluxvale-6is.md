# beads Task: 6is — Implement runtime config injection for SPA

## Goal
Replace build-time env vars with runtime config injection so values like `AUTHENTIK_BASE_URL` and `APP_DOMAIN` can be configured via Kubernetes environment variables/ConfigMaps without rebuilding the Docker image.

## Context
PR #137 added `VITE_AUTHENTIK_BASE_URL` as a Docker build arg, but this still requires rebuilding the image when the value changes. The user wants a GitOps/Kubernetes-native approach where configuration is injected at container runtime. Since Vite bakes `import.meta.env` into the JS bundle at build time, runtime config requires a different pattern: serving a `config.js` file generated at container startup from environment variables.

## Decisions
- **config.js pattern**: `public/config.js` contains dev defaults, gets copied to `dist/` during build. At container startup, `docker-entrypoint.sh` overwrites it with values from environment variables.
- **Global variable**: `window.__FLUXVALE_CONFIG__` holds runtime config. Loaded via `<script>` tag in `index.html` before the app bundle.
- **Fallback chain**: Runtime config > `import.meta.env` > hardcoded default. This ensures dev mode works without changes.
- **No-cache headers**: nginx serves `config.js` with `no-store` to prevent stale config.
- **Removed build-arg**: The `VITE_AUTHENTIK_BASE_URL` Docker build arg and CI secret passthrough from PR #137 are no longer needed.
- **Configurable values**: `AUTHENTIK_BASE_URL` and `APP_DOMAIN` (both public URLs).

## References
- `apps/web/Dockerfile`
- `apps/web/docker-entrypoint.sh`
- `apps/web/public/config.js`
- `apps/web/nginx.conf`
- `apps/web/src/api/auth-config.ts`
- `apps/web/src/config.ts`
- `.github/workflows/ci.yml`, `web-build.yml`, `web-publish.yml`
- Supersedes: fluxvale-nmb (build-arg approach)
- Parent epic: fluxvale-0vj

## Validation
- All 203 tests pass including new runtime config test
- TypeScript typecheck passes
- ESLint passes
- Docker build succeeds (validated via CI)

## Completion
- **Status:** Closed
- **Claimed at:** 2026-06-11
- **Closed at:** 2026-06-11
- **Merged via:** PR #139
- **Outcome:** Replaced build-time env vars with runtime config injection via config.js generated at container startup from environment variables.
