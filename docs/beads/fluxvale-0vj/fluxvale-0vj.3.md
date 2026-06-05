# beads Task: nna.6 — Switch Phoenix Auth to OIDC (Cutover)

## Goal

Phoenix uses OIDC as its primary auth. Magic links are removed.

## Context

At this point, OIDC login works alongside magic links (`nna.3`, `nna.4`). This task flips the switch: auth plugs validate OIDC sessions, magic link code is removed, and tests are updated.

This will be the largest PR in the epic. The app won't be in a broken intermediate state because OIDC is already working — we're just removing the old path.

## Decisions

- **Clean cut**: remove all magic link code, no dual auth support. User base is small enough for this.
- **Existing sessions**: magic link sessions expire naturally (30-day cookie). No forced logout needed.
- **Auth plugs unchanged in mechanism**: plugs still read `:user_id` from session. Only the *login flow* that sets the session changes (OIDC callback instead of magic link verify).

## Steps

1. Update auth plugs if needed (session validation stays the same, verify OIDC callback sets compatible session)
2. Remove magic link routes from router
3. Remove magic link controller actions
4. Remove `Token` resource and migration
5. Remove `MagicLinkSender` module
6. Remove AshAuthentication magic link strategy from User resource
7. Clean up related config (magic link secrets, etc.)
8. Update existing auth tests for OIDC flow
9. Add tests for OAuth2 callback, token validation, user provisioning
10. Verify full login flow works end-to-end

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.8` (OIDC claims mapping must work)
- Auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Auth plugs: `apps/platform/lib/flux_vale_web/plugs/authenticate.ex`
- Token resource: `apps/platform/lib/flux_vale/domains/identity/resources/token.ex`
- Magic link sender: `apps/platform/lib/flux_vale/domains/identity/senders/magic_link_sender.ex`
- Router: `apps/platform/lib/flux_vale_web/router.ex`

## Validation

- [ ] Login via Authentik works end-to-end
- [ ] No magic link routes exist in router
- [ ] No magic link controller actions or senders remain
- [ ] `Token` resource and table removed
- [ ] Session validation works with OIDC sessions
- [ ] All auth tests pass
- [ ] No references to magic link remain in codebase

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
