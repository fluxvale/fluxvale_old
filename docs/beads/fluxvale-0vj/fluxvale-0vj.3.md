# beads Task: 0vj.3 — Switch Phoenix Auth to OIDC (Cutover)

## Goal

Phoenix uses OIDC as its primary auth. Magic links are removed.

## Context

At this point, OIDC login works alongside magic links (`0vj.6`, `0vj.8`). This task flips the switch: auth plugs validate OIDC sessions, magic link code is removed, and tests are updated.

This will be the largest PR in the epic. The app won't be in a broken intermediate state because OIDC is already working — we're just removing the old path.

## Decisions

- **Clean cut**: remove all magic link code, no dual auth support. User base is small enough for this.
- **Existing sessions**: magic link sessions expire naturally (30-day cookie). No forced logout needed.
- **Auth plugs unchanged in mechanism**: plugs still read `:user_id` from session. Only the *login flow* that sets the session changes (OIDC callback instead of magic link verify).
- **AuthController slimmed, not deleted**: The controller still handles `/api/me` and `/api/auth/logout` — both are session-agnostic endpoints needed regardless of auth provider. Only the magic link actions (`request_magic_link`, `verify_magic_link`) are removed.
- **Token resource removed**: The `Token` resource was used by AshAuthentication's magic link strategy for storing magic link tokens. The OIDC flow uses Authentik's token management instead, so this resource and its database table are no longer needed.
- **Migration strategy**: Add a new migration to drop the `tokens` table (and potentially the `user_tokens` table if AshAuthentication created one). Keep the migration that added `oidc_sub` — it's still valid.
- **No AshAuthentication removal**: We keep `AshAuthentication` as a dependency because the OIDC strategy uses it. We only remove the `magic_link` strategy block.
- **Tests rewritten, not patched**: The auth_controller_test.exs tests are dominated by magic link flow tests. Rewrite them to test only `/me` and `/logout` endpoints. The OIDC-specific tests in `auth_plug_test.exs` already exist and cover registration, claims mapping, and callback handling.

- **Token resource kept**: The OIDC strategy still uses `Token` via `AshAuthentication.GenerateTokenChange` in the `register_with_authentik` action. The `tokens do ... end` block in User resource is still required.

## Steps

### Phase 1: Remove magic link strategy from User resource

1. Remove the `magic_link :magic_link do ... end` block from `user.ex`
2. Remove the `MagicLinkSender` alias from `user.ex` imports
3. Update moduledoc to remove magic link reference

### Phase 2: Remove magic link routes from router

4. Remove `post("/auth/magic-link", ...)` and `post("/auth/verify", ...)` from router

### Phase 3: Slim down AuthController

5. Remove `request_magic_link/2` and `verify_magic_link/2` actions
6. Remove `AshAuthentication.Strategy` and `FluxVale.Identity` aliases
7. Update moduledoc

### Phase 4: Delete magic link support modules

8. Delete `senders/magic_link_sender.ex` and its test file
9. Remove empty `senders/` directories

### Phase 5: Token resource — SKIPPED

The OIDC strategy uses `GenerateTokenChange` which requires the Token resource. Kept as-is.

### Phase 6: Clean up config

10. Remove `bypass_require_interaction_for_magic_link?: true` from `config.exs`
11. Update runtime.exs comment about magic links

### Phase 7: Update tests

12. Rewrite `auth_controller_test.exs` — removed magic link describe blocks, kept `/me` and `/logout`
13. Remove magic link regression test from `auth_plug_test.exs`

### Phase 8: Documentation

14. Update root `AGENTS.md` auth flow section from Magic Link to OIDC
15. Update web app description from "magic link authentication" to "Authentik OIDC authentication"
16. Update CHANGELOG

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.8` (OIDC claims mapping must work)
- User resource: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`
- Auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Auth plugs: `apps/platform/lib/flux_vale_web/plugs/authenticate.ex`
- AuthPlug (OIDC): `apps/platform/lib/flux_vale_web/plugs/auth_plug.ex`
- Token resource: `apps/platform/lib/flux_vale/domains/identity/resources/token.ex` (kept)
- Magic link sender: DELETED `apps/platform/lib/flux_vale/domains/identity/senders/magic_link_sender.ex`
- Identity domain: `apps/platform/lib/flux_vale/domains/identity.ex`
- Router: `apps/platform/lib/flux_vale_web/router.ex`
- SetUserFromOidc change: `apps/platform/lib/flux_vale/domains/identity/changes/set_user_from_oidc.ex`
- Secrets: `apps/platform/lib/flux_vale/domains/identity/secrets.ex`

## Validation

- [x] `mix test` passes with no failures (312 tests, 0 failures)
- [x] `mix lint.ci` passes with no warnings
- [x] `mix dialyzer` passes with no errors
- [x] No magic link routes exist in router
- [x] No magic link controller actions or senders remain
- [x] `Token` resource kept (OIDC strategy requires it)
- [x] Session validation works with OIDC sessions (`/me`, `/logout`)
- [x] OIDC callback still sets `:user_id` in session (existing `auth_plug_test.exs` tests pass)
- [x] No references to magic link remain in `lib/` or `test/` directories
- [x] AshAuthentication still initializes correctly with only the OIDC strategy
- [x] Root AGENTS.md auth flow updated from Magic Link to OIDC
- [x] CHANGELOG updated

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-08
- **Closed at:** 2026-06-08
- **Merged via:** PR #126
- **Outcome:** Removed all magic link authentication code from the Phoenix backend. AuthController slimmed to session management only (/me, /logout). Token resource retained for OIDC strategy. All 312 tests pass. AGENTS.md and CHANGELOG updated.
