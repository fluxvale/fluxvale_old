# beads Task: vk7 — PAT/API-key auth backend + minting task

## Goal

Add personal-access-token (PAT) / API-key authentication to the platform API, so headless clients (Bruno smoke now, the CLI app later) can authenticate via `Authorization: Bearer <token>` instead of a browser session.

## Context

Foundation for the Bruno-against-staging epic (`fluxvale-08p`) and the future CLI. Web stays Authentik OIDC (browser session) — unchanged.

Recon against `ash_authentication` 4.13.7 (already a dep) shows the infrastructure is **already configured and the API is ready** — this task is wiring, not greenfield:

- `user.ex:22-27`: `tokens enabled?(true)`, `Token` resource, signing secret, `require_token_presence_for_authentication?(true)`, `GenerateTokenChange` on the OIDC register action.
- **Minting** is one call: `AshAuthentication.Jwt.token_for_user(user)` signs the JWT **and** stores the token record (`maybe_store_token`), so `require_token_presence` is satisfied. Default `purpose: :user` matches what validation looks for.
- **Validation** is one call: `AshAuthentication.Plug.Helpers.retrieve_from_bearer(conn, :flux_vale)` verifies the JWT, requires the token record to exist (i.e. honors revocation), loads the user, and assigns `conn.assigns.current_user`.
- **`SetAshActor`** (`set_ash_actor.ex`) already reads `conn.assigns[:current_user]` — so once `retrieve_from_bearer` sets it, the existing actor/policy plumbing is unchanged.
- **Revocation**: `AshAuthentication.TokenResource.Actions.revoke(token_resource, token)` removes the record → future `retrieve_from_bearer` rejects it.
- **Gap**: the `:api` pipeline's `Authenticate` plug (`authenticate.ex`) is session-only (`get_session(:user_id)`) and ignores bearer tokens. That's the one piece to finish.

## Decisions

- **Reuse AshAuthentication end-to-end** — no bespoke `ServiceToken` resource. `token_for_user` to mint, `retrieve_from_bearer` to validate, token-resource `revoke` to revoke. One auth path serves the CLI + Bruno + any API integration.
- **Extend `Authenticate` to be bearer-first, session-fallback**: if `Authorization: Bearer …` is present, `retrieve_from_bearer` and use the resulting `current_user`; otherwise fall back to today's session lookup. Web (cookie) auth is unchanged; bearer is purely additive.
- **PAT lifetime is long-lived.** AshAuthentication's default token lifetime is **7 days** (`jwt.ex:7`, not overridden in `user.ex`) — too short for a CLI/API key. Mint PATs with a far-future `exp` (365 days) via the `extra_claims`/`opts` on `token_for_user`. Revocation is the invalidation path. (Exact lifetime tunable; 365 is the starting point.)
- **Minting via a release task**: `FluxVale.Release.create_pat(email)` — finds the user, calls `token_for_user` with the long-lived `exp`, prints the token once. Matches the existing `FluxVale.Release.migrate` / `.seed` pattern (`bin/seed`, `bin/migrate` overlays).
- **Revocation via a release task**: `FluxVale.Release.revoke_pat(token)` — for operators to invalidate. (Self-service UI is deferred to `fluxvale-eqh`.)
- **User-scoped, v1**: a PAT authorizes as its owner; existing Ash policies apply unchanged. No scopes / per-token permissions / rate-limiting in v1 (deferred).
- **`TOKEN_SIGNING_SECRET`** must be present in any env using PATs. It's already required in prod (AGENTS.md security checklist) and staging needs it for OIDC — no new prod gating, just confirm the compose/dev fallback still applies for tests.
- **Required fix: `store_all_tokens?(true)`** in `user.ex`'s `tokens do` block. The resource had `require_token_presence_for_authentication?(true)` but **not** `store_all_tokens?`, so `Jwt.token_for_user` never persisted a token record — and `retrieve_from_bearer` (via `validate_token`) requires one. This was a pre-existing misconfiguration that only "worked" because the API never validated bearer tokens (session-only). Enabling `store_all_tokens?` is what makes minted tokens validatable (and revocable).

## Scope Boundaries

- **In:** bearer-token validation in the `:api` pipeline (via `retrieve_from_bearer`); `FluxVale.Release.create_pat/1` + `revoke_pat/1`; long-lived PAT `exp`; tests (bearer authenticates, session still works, revoked token rejected, policies still enforced, minting produces a working token).
- **Out:** Dashboard self-service UI (`fluxvale-eqh`, deferred). Token scopes/expiration UI. Rate limiting. A JSON:API endpoint for PAT CRUD (release tasks suffice until the UI epic).

## Implementation outline

1. `authenticate.ex` — detect `Authorization: Bearer`; if present, `AshAuthentication.Plug.Helpers.retrieve_from_bearer(conn, :flux_vale)` and read `conn.assigns.current_user`; else existing session lookup. Assign `current_user` either way.
2. `lib/flux_vale/release.ex` — `create_pat(email)` (look up user → `Jwt.token_for_user` with long `exp` → `{:ok, token}`; print) and `revoke_pat(token)` (token-resource `revoke`).
3. Tests (`pat_auth_test.exs` or similar, ConnCase):
   - Bearer token authenticates against `/api/json/pods` (returns the user's pods, not the empty unauth list).
   - Session auth still works (no regression on the web path).
   - A revoked token is rejected (403/empty as policy dictates).
   - `create_pat` mints a token that authenticates; the actor is the PAT's owner (policy-enforced).
   - No bearer + no session → unauthenticated (unchanged).

## Live Server Execution

None. All local/test/CI. (Minting a PAT *on staging* for Bruno is an operator action under `fluxvale-08p`, not this task.)

## Validation

Validated locally (Postgres via `postgres18` container):

- `mix test` → **404 tests, 0 failures** (no regressions from the `store_all_tokens?` or `Authenticate` changes).
- New `authenticate_test.exs` → **6/6 pass**: valid PAT authenticates (`/api/me` 200 + email), unauth → 401, revoked PAT → 401, malformed header → 401, session still works (no web regression), and the 365-day `exp` override takes precedence over the default 7-day lifetime.
- `mix compile --warnings-as-errors`, `mix lint.ci` (format + credo), `mix dialyzer` → all green.
- `mix coveralls.json` → **94.4%** (baseline 93.64%, **+0.76%** — no drop). `release.ex` is uncovered by design (release tasks aren't ExUnit-testable, like the existing `migrate`/`seed`); one defensive `{:error, _}` branch in `authenticate.ex` is uncovered (hard to trigger without mocking).

## References

- `apps/platform/lib/flux_vale_web/plugs/authenticate.ex` (extended — bearer-first, session-fallback)
- `apps/platform/lib/flux_vale_web/plugs/set_ash_actor.ex` (reads `current_user` — unchanged)
- `apps/platform/lib/flux_vale/domains/identity/resources/user.ex:22-28` (added `store_all_tokens?(true)`)
- `apps/platform/lib/flux_vale/release.ex` (`create_pat` / `revoke_pat`)
- `deps/ash_authentication`: `Jwt.token_for_user/4`, `Plug.Helpers.retrieve_from_bearer/3`, `TokenResource.Actions.revoke/3`
- Consumers: `fluxvale-08p` (Bruno staging epic), future CLI

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-30
- **Closed at:** 2026-07-02
- **Merged via:** PR #237
- **Outcome:** PAT/API-key bearer-token auth added — `Authenticate` plug is bearer-first/session-fallback, `store_all_tokens?(true)` enabled (fixes a pre-existing misconfig), and PAT logic lives on the resources as Ash actions (`User.mint_pat/1`, `Token.revoke/1`) with `release.ex` as a thin I/O shell. Unblocks `fluxvale-08p.1` (Bruno staging collection). Follow-up `fluxvale-syz` (token pruning) filed.
