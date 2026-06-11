# beads Task: 52b — Skip Authentik end-session redirect in dev mode logout

## Goal
Skip the Authentik end-session redirect during logout when running in dev mode, since Authentik isn't running locally.

## Context
The logout flow unconditionally redirects to `AUTHENTIK_BASE_URL/application/o/end-session/` (defaults to `http://localhost:9000`). In dev mode (`VITE_AUTH_MODE=dev`), no Authentik instance exists, so users see a connection error after logging out.

## Decisions
- Check `isDevAuth` in the `useLogout` `onSuccess` handler before redirecting to Authentik
- In dev mode, redirect directly to `/login` after dropping the Phoenix session
- Added test for the dev mode logout path

## References
- `apps/web/src/api/hooks.ts`
- `apps/web/src/api/auth-config.ts`
- Related: fluxvale-nmb (Docker build arg fix), fluxvale-0vj (Authentik epic)

## Validation
- All 202 tests pass including new dev mode logout test
- TypeScript typecheck passes

## Completion
- **Status:** Closed
- **Claimed at:** 2026-06-11
- **Closed at:** 2026-06-11
- **Merged via:** PR #138
- **Outcome:** Added isDevAuth check in useLogout to skip Authentik end-session redirect in dev mode.
