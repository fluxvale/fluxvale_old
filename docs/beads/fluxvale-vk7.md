# beads Task: vk7 — PAT/API-key auth backend + minting task

## Goal

Add personal-access-token (PAT) / API-key authentication to the platform API, so headless clients (Bruno smoke now, the CLI app later) can authenticate via `Authorization: Bearer <token>` instead of a browser session.

## Context

Foundation for the Bruno-against-staging epic (`fluxvale-08p`) and the future CLI. Web stays Authentik OIDC (browser session) — unchanged. AshAuthentication token infra is **already configured** (`user.ex:22-27`: `tokens enabled?(true)`, the `Token` resource, signing secret, `GenerateTokenChange`) but the `:api` pipeline's `Authenticate` plug (`authenticate.ex`) is session-only and ignores tokens entirely. This task finishes that wiring and adds a PAT issuance path — it is *not* building auth from scratch.

## Decisions

- **Reuse AshAuthentication** (no bespoke `ServiceToken` resource). The token infra exists; this serves the CLI + Bruno + any future API integration from one path.
- **Web stays Authentik/session**; PATs are the headless path only.
- The `:api` pipeline validates `Authorization: Bearer <token>` via AshAuthentication and loads the owning user as the Ash actor (same actor model as the session path), so existing policies apply unchanged.
- PATs are **user-scoped** (a PAT authorizes as its owner).
- **Minting:** a release task (`FluxVale.Release.create_pat(email)`) prints a token once — enough for Bruno/CI now. **No product UI yet** (deferred to `fluxvale-eqh`, CLI era).

## Scope Boundaries

- **In:** PAT/API-key as an AshAuthentication-compatible token; `:api` bearer validation; issue/revoke actions; minting release task; policy + tests.
- **Out:** Dashboard UI for self-service PAT management (`fluxvale-eqh`, deferred). Token scopes/expiration/rate-limiting (v1: simple owner-scoped tokens).

## References

- `apps/platform/lib/flux_vale_web/plugs/authenticate.ex` (session-only plug to extend)
- `apps/platform/lib/flux_vale/domains/identity/resources/user.ex:22-27` (tokens already enabled)
- `apps/platform/lib/flux_vale/domains/identity/secrets.ex` (signing secret)
- Consumers: `fluxvale-08p` (Bruno staging epic), future CLI epic

## Validation

_To be completed during implementation._

## Completion

- **Status:** Planning
