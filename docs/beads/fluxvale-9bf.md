# beads Task: 9bf — Fix Authentik end-session URL to include application slug

## Goal

Fix the logout redirect by constructing the correct Authentik end-session URL, which must include the OIDC application slug (e.g., `fluxvale-staging`).

## Context

The frontend's `authentikUrls.endSession()` function hardcoded the absolute path `/application/o/end-session/` against the base `AUTHENTIK_BASE_URL`. But Authentik's end-session endpoint is application-specific: the correct URL is `/application/o/<app-slug>/end-session/`. Without the slug, the URL doesn't resolve to a valid Authentik endpoint — Authentik bounces it to `.well-known/openid-configuration`, breaking the logout redirect flow entirely.

This was discovered on staging after PR #143 (redirect logout to `/` instead of `/login`). The code change was correct but the end-session URL was wrong, so the user still ended up on `/login`.

## Decisions

- **Align web's `AUTHENTIK_BASE_URL` with the platform's.** Both staging and production kustomizations now set the web deployment's `AUTHENTIK_BASE_URL` to include the application slug (e.g., `https://id.fluxvale.com/application/o/fluxvale-staging`), matching what the platform deployment already uses.
- **`endSession` appends `end-session/` relative to the base URL** instead of hardcoding the absolute path. Handles trailing-slash edge case.
- **`.env.example` updated** to document the correct format with the application path.

## References

- OIDC well-known config confirms correct endpoint: `/application/o/fluxvale-staging/end-session/`
- auth-config: `apps/web/src/api/auth-config.ts` (`endSession`)
- Staging kustomization: `infra/flux/staging/kustomization.yaml`
- Production kustomization: `infra/flux/production/kustomization.yaml`
- Previous fix: PR #143 (redirect logout to `/`)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR #144
- **Outcome:** Fixed `endSession()` to append `end-session/` relative to `AUTHENTIK_BASE_URL` (which now includes the app slug). Updated both staging and production kustomizations to set the web deployment's `AUTHENTIK_BASE_URL` to the full application path. Aligned all defaults and docs.
