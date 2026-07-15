# beads Task: syz — Prune expired tokens (store_all_tokens table growth)

## Goal

Add a janitor that prunes expired rows from the `tokens` table, both as a manual `Release.prune_tokens/0` task and as a periodic Oban cron job.

## Context

`fluxvale-vk7` enabled `store_all_tokens?(true)`, so every OIDC login and every PAT mint writes a row to `tokens`. PATs live 365 days, and nothing currently deletes expired rows. Over time the table accumulates and revocation lookups (`validate_token` queries by `jti`) scan more rows than necessary.

The `tokens` table has `expires_at` (utc_datetime, NOT NULL) but no index on it — only `[:subject]` is indexed.

## Decisions

### AshOban trigger vs. raw Oban worker

AGENTS.md says "prefer Ash extensions (ash_oban over raw Oban)." However, AshOban triggers are **per-record** — a trigger with `where expr(expires_at < now())` would enqueue one job per expired token. For a bulk cleanup that may touch hundreds of rows, that's wasteful (N jobs instead of 1 bulk delete).

This is a different shape from ozu.2 (pod deployment — a per-record operation where ash_oban fits). The bulk-cleanup pattern calls for a single Oban worker that calls a bulk destroy action.

**Decision: raw Oban worker + cron.** Business logic (the destroy action) lives on the Token resource and is unit-tested there; the Oban worker is a thin scheduler, same as `Release.prune_tokens/0` is a thin I/O shell.

### Business logic on the domain, not the resource

The `Ash.Query.filter/2` macro doesn't expand inside resource modules that `use Ash.Resource` (Spark DSL compilation conflict). The `prune_expired_tokens/1` function lives on the `FluxVale.Identity` domain module (following the `Accounts.provision_personal_org/1` pattern) with `require Ash.Query`.

### Using `:read_expired` instead of custom filter

AshAuthentication.TokenResource already provides a `:read_expired` read action with `filter expr(expires_at < now())`. This is exactly the filter we need, so `prune_expired_tokens/1` uses `Ash.Query.for_read(:read_expired, %{})` directly instead of building a custom filter.

### Revoked tokens

The beads issue mentions "already-revoked rows past retention." AshAuthentication.TokenResource's `revoke_token` action deletes the row, so revoked tokens are already gone — no separate handling needed. Prune filters solely on `expires_at < now()`.

### Cron schedule

Daily at 03:00 UTC — low-traffic window, frequent enough to prevent accumulation, infrequent enough to avoid noise.

## References

- Introduced by: fluxvale-vk7 (store_all_tokens?(true))
- Table: `tokens` (migration 20260407035920_UsersAndTokens); AshAuthentication.TokenResource
- Token resource: `apps/platform/lib/flux_vale/domains/identity/resources/token.ex`
- Release module: `apps/platform/lib/flux_vale/release.ex`
- Oban config: `apps/platform/config/config.exs`, `apps/platform/lib/flux_vale/application.ex`

## Validation

- Unit test: insert tokens with past/future `expires_at`, call `Token.prune_expired!()`, assert only expired ones are deleted.
- Unit test: Oban worker `perform/1` calls `Token.prune_expired!()` and returns `:ok`.
- `MIX_ENV=test mix coveralls.json` from `apps/platform` — no coverage regression.
- `mix lint.ci` and `mix dialyzer` pass.
- `mix ash.codegen` — verify no unintended migrations (pods nullable drift).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-15
- **Merged via:** PR #TBD
- **Outcome:** Added daily Oban cron job + manual Release task that prunes expired token rows via the existing `:read_expired` action. New `expires_at` index improves prune query performance.
