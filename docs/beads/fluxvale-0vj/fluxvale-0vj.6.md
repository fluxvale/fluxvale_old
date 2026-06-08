# beads Task: 0vj.6 — Add OIDC Client Library and OAuth2 Routes to Phoenix

## Goal

Phoenix has OIDC authentication via AshAuthentication's built-in `:oidc` strategy. Authentik acts as the OIDC provider. Magic links still work — this is additive only.

## Context

Authentik is deployed and configured (`0vj.1`, `0vj.2`, `0vj.11`, `0vj.12`). Now Phoenix needs the ability to initiate and complete OIDC flows.

The project already uses `ash_authentication` 4.13.7 with a fully configured magic link strategy on the User resource. AshAuthentication ships a first-class `AshAuthentication.Strategy.Oidc` strategy that wraps the `assent` library under the hood — no need to add `assent` or `oidcc` directly.

The OIDC strategy provides:
- **Authorize/callback endpoints** automatically via `AshAuthentication.Plug` routing
- **Token exchange and validation** via `assent` (bundled with `ash_authentication`)
- **User registration/sign-in** via configurable upsert actions
- **Nonce and state management** built-in (CSRF protection)

## Decisions

- **Library choice**: `AshAuthentication.Strategy.Oidc` (uses `assent` internally). No direct dependency on `assent` or `oidcc` needed — `ash_authentication` already depends on `assent`.
- **Additive only**: no existing routes or strategies are removed. Magic link auth continues to work.
- **Routing approach**: Use `AshAuthentication.Plug` to create an `AuthPlug` module, then forward `/auth` to it. This gives us `/auth/oidc` request and callback routes automatically. The existing manual auth routes (`/api/auth/magic-link`, `/api/auth/verify`) remain in the router.
- **Session storage**: OIDC auth stores user in server-side session (same cookie mechanism as magic links). The `handle_success/4` callback in `AuthPlug` will set `:user_id` in the session, consistent with the existing `AuthController.verify_magic_link/2`.
- **Registration**: `registration_enabled?(true)` with an upsert action keyed on email. New users from Authentik are auto-created; returning users are signed in.
- **Config**: Authentik client ID, secret, and base URL stored as env vars, resolved via the existing `FluxVale.Identity.Secrets` module (extended with new `secret_for` clauses).
- **No `identity_resource` for now**: The OIDC strategy supports a `UserIdentity` resource for tracking multiple providers per user. We'll set `identity_resource: false` for simplicity — one provider (Authentik) is sufficient until multi-provider support is needed.

## Steps

### 1. Add `assent` as an explicit dependency in `mix.exs`

Although `ash_authentication` already depends on `assent`, adding it explicitly ensures version pinning and makes the dependency visible:

```elixir
{:assent, "~> 0.2"}
```

### 2. Extend `FluxVale.Identity.Secrets` with OIDC config clauses

Add `secret_for/4` clauses for the OIDC strategy's required secrets:

```elixir
def secret_for([:authentication, :strategies, :authentik, :client_id], _resource, _opts, _context) do
  {:ok, System.get_env("AUTHENTIK_CLIENT_ID")}
end

def secret_for([:authentication, :strategies, :authentik, :client_secret], _resource, _opts, _context) do
  {:ok, System.get_env("AUTHENTIK_CLIENT_SECRET")}
end

def secret_for([:authentication, :strategies, :authentik, :site], _resource, _opts, _context) do
  {:ok, System.get_env("AUTHENTIK_BASE_URL")}  # e.g. "https://auth.fluxvale.com"
end

def secret_for([:authentication, :strategies, :authentik, :redirect_uri], _resource, _opts, _context) do
  {:ok, System.get_env("AUTHENTIK_REDIRECT_URI")}  # e.g. "http://localhost:4000/auth"
end
```

### 3. Add OIDC strategy to the User resource

Add an `:oidc` strategy named `:authentik` alongside the existing `magic_link` strategy in `user.ex`:

```elixir
strategies do
  magic_link :magic_link do
    # ... existing config unchanged
  end

  oidc :authentik do
    client_id FluxVale.Identity.Secrets
    client_secret FluxVale.Identity.Secrets
    site FluxVale.Identity.Secrets
    redirect_uri FluxVale.Identity.Secrets
    authorize_url "/application/o/authorize/"
    token_url "/application/o/token/"
    userinfo_url "/application/o/userinfo/"
    authorization_params scope: "openid email profile"
    nonce true
    registration_enabled?(true)
    register_action_name :register_with_authentik
  end
end
```

### 4. Create the `register_with_authentik` upsert action on User

Add a create action that upserts by email, extracting user info from the OIDC claims:

```elixir
actions do
  # ... existing actions

  create :register_with_authentik do
    argument :user_info, :map, allow_nil?: false
    argument :oauth_tokens, :map, allow_nil?: false

    upsert? true
    upsert_identity :unique_email

    change AshAuthentication.GenerateTokenChange

    change fn changeset, _ctx ->
      user_info = Ash.Changeset.get_argument(changeset, :user_info)

      changeset
      |> Ash.Changeset.change_attribute(:email, user_info["email"])
      |> Ash.Changeset.change_attribute(:confirmed_at, DateTime.utc_now())
    end
  end
end
```

### 5. Create `FluxValeWeb.AuthPlug` module

Create `lib/flux_vale_web/plugs/auth_plug.ex`:

```elixir
defmodule FluxValeWeb.AuthPlug do
  use AshAuthentication.Plug, otp_app: :flux_vale

  def handle_success(conn, _activity, user, _token) do
    conn
    |> store_in_session(user)
    |> configure_session(renew: true)
    |> put_session(:user_id, user.id)
    |> redirect_to_frontend()
  end

  def handle_failure(conn, _activity, _reason) do
    conn
    |> Phoenix.Controller.redirect(to: "/login?error=auth_failed")
  end

  defp redirect_to_frontend(conn) do
    web_url = Application.get_env(:flux_vale, :web_url, "http://localhost:3000")
    Phoenix.Controller.redirect(conn, external: "#{web_url}/dashboard")
  end
end
```

### 6. Add auth forwarding route in `router.ex`

Add a new scope for AshAuthentication's plug-based routing:

```elixir
scope "/auth" do
  pipe_through([:browser, :fetch_session])

  forward("/", FluxValeWeb.AuthPlug)
end
```

This gives us:
- `GET /auth/authentik` — initiates OIDC flow, redirects to Authentik
- `GET /auth/authentik/callback` — Authentik redirects back here after login

### 7. Add dev/test environment config

In `config/dev.exs` and `config/test.exs`:

```elixir
config :flux_vale, :authentik,
  client_id: "dev-client-id",
  client_secret: "dev-client-secret",
  base_url: "http://localhost:9000",
  redirect_uri: "http://localhost:4000/auth"
```

### 8. Run `mix ash.codegen` and migrate

Generate the migration for any resource changes (upsert identity, etc.):

```bash
mix ash.codegen add_authentik_oidc_strategy
mix ash.migrate
```

### 9. Add tests

- **Authorize redirect test**: `GET /auth/authentik` returns 302 to Authentik
- **Callback test**: Mock OIDC callback, verify session cookie is set with `user_id`
- **Registration test**: New user is created from OIDC claims
- **Upsert test**: Returning user is matched by email, not duplicated
- **Magic link regression**: Existing magic link tests still pass

### 10. Manual verification

1. Ensure Authentik is accessible (e.g., `http://localhost:9000` for dev)
2. Hit `http://localhost:4000/auth/authentik`
3. Login at Authentik
4. Verify callback redirects to frontend with session cookie
5. Verify `GET /api/me` returns the OIDC-authenticated user
6. Verify magic link still works end-to-end

## Files to Create/Modify

| File | Change |
|------|--------|
| `apps/platform/mix.exs` | Add `assent` dependency |
| `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` | Add `:oidc :authentik` strategy + `register_with_authentik` action |
| `apps/platform/lib/flux_vale/domains/identity/secrets.ex` | Add OIDC secret clauses |
| `apps/platform/lib/flux_vale_web/plugs/auth_plug.ex` | **New** — AshAuthentication.Plug module |
| `apps/platform/lib/flux_vale_web/router.ex` | Add `/auth` scope forwarding to AuthPlug |
| `apps/platform/config/dev.exs` | Add Authentik dev config |
| `apps/platform/config/test.exs` | Add Authentik test config |
| `apps/platform/priv/resource_snapshots/` | Updated snapshots from `ash.codegen` |
| `apps/platform/test/` | New test file(s) for OIDC flow |

## References

- Parent epic: `fluxvale-0vj`
- Depends on: `fluxvale-0vj.2`, `fluxvale-0vj.11`, `fluxvale-0vj.12` (all complete)
- Blocks: `fluxvale-0vj.5` (React login/callback), `fluxvale-0vj.8` (OIDC claims mapping)
- [AshAuthentication.Strategy.Oidc docs](https://ash-authentication.hexdocs.pm/3.11.0/AshAuthentication.Strategy.Oidc.html)
- [AshAuthentication.Strategy.OAuth2 docs](https://ash-authentication.hexdocs.pm/3.11.0/AshAuthentication.Strategy.OAuth2.html)
- [AshAuthentication.Plug docs](https://ash-authentication.hexdocs.pm/3.11.0/AshAuthentication.Plug.html)
- Current auth controller: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Current router: `apps/platform/lib/flux_vale_web/router.ex`
- Current secrets: `apps/platform/lib/flux_vale/domains/identity/secrets.ex`

## Validation

- [ ] `GET /auth/authentik` redirects to Authentik login page
- [ ] After Authentik login, callback sets session cookie with `user_id`
- [ ] New users are auto-registered from OIDC claims (email)
- [ ] Returning users are matched by email (upsert, no duplicates)
- [ ] Magic link routes still work (no regressions)
- [ ] All secrets read from environment variables
- [ ] Tests pass for new OIDC endpoints
- [ ] `mix precommit` passes (compile, lint, dialyzer, tests)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-08
- **Closed at:** 2026-06-08
- **Merged via:** PR #122
- **Outcome:** Added `AshAuthentication.Strategy.Oidc` strategy named `:authentik` to the User resource alongside existing magic link. Created `FluxValeWeb.AuthPlug` module for OAuth2 request/callback routing. Routes: `GET /auth/user/authentik` (redirect to Authentik), `GET /auth/user/authentik/callback` (Authentik redirects back). All secrets resolved via env vars through the existing Secrets module with per-key type-appropriate defaults. Registration uses upsert on email with nil/empty email validation and auto-confirmed_at when email_verified. Guardrail migration restored (pods.user_id NOT NULL). 20 tests covering strategy registration, routing, user creation/upsert, secrets resolution, AuthPlug callbacks, and magic link regression. Code review addressed 7 findings (critical through low severity). Harness tightened in PR #123 (UnsafeToAtom credo check, migration review step, ash.codegen docs, OIDC review patterns).
