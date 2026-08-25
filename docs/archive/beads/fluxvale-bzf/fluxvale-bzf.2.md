# fluxvale-bzf.2 — Welcome credits on signup

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1` ✓

## Goal
Grant welcome credits to new users automatically on signup, via both the OIDC and dev-login paths.

## Context
The billing foundation (`bzf.1`) shipped `Wallet`, `CreditTransaction`, `ensure_wallet/1`, and `post/5`. The `:welcome` reason enum already exists. This task wires credit-granting into the signup flow.

Both signup paths funnel through `Accounts.provision_personal_org/1`:
1. **OIDC** → `User.register_with_authentik` → `ProvisionPersonalOrg` change → `Accounts.provision_personal_org/1`
2. **Dev-login** → `AuthController.find_or_create_dev_user` → `Accounts.provision_personal_org!/1`

`provision_personal_org/1` is idempotent: the `:none -> create_personal_org(user)` branch runs **only on first signup**. Currently the function returns `{:ok, org}` indistinguishably for "already existed" vs "just created" — so callers can't tell whether to grant credits.

## Decisions

- **Signal first-creation via return type, not internal coupling.** Modify `provision_personal_org/1` to return `{:ok, org, created :: boolean()} | {:error, term()}`. Callers grant credits only when `created?` is true. This avoids an Accounts → Billing domain dependency cycle (Billing already depends on Accounts via Organization), keeps the provisioning function focused on org creation, and makes the welcome-credit policy explicit in the caller.
  - Rejected alternative: embed `Billing.grant_welcome_credits` inside `create_personal_org/1` directly. Simpler (fewer touchpoints) but creates a circular module dependency (Accounts → Billing → Accounts) and couples provisioning to billing policy. Revisit if a third signup path is added that makes the caller-by-caller approach unwieldy.

- **Add `Billing.grant_welcome_credits/1` as a public domain API.** Takes an org, calls `ensure_wallet!` then `post(wallet, :credit, amount, :welcome)`. Reusable by future tasks (promotional credits, manual adjustments). Follows the `ensure_wallet`/`post` pattern. No `idempotency_key` — the caller is responsible for calling it once (enforced by the `created?` flag). The `operations.ex` docstring already documents this as the expected pattern for "one-off welcome credits."

- **Configurable amount via app-env.** Compile-time default in `config.exs`, env-driven override in `runtime.exs` (prod). Read via `Application.get_env(:flux_vale, :welcome_credit_amount, 300)`. Default: 300 (= $3.00 USD).

- **Epic-level decision: 1 credit = 1 USD cent.** All billing tasks (`bzf.2`–`bzf.8`) use this peg. Integer credits map directly to USD cents (e.g. 300 credits = $3.00, 1000 credits = $10.00). Keeps everything integer-safe, avoids floats, and is trivially human-readable. Applies to wallets, welcome credits, buy-credits (`bzf.3`), usage metering (`bzf.4`), and the billing frontend (`bzf.7`).

- **Grant failure propagates.** If `grant_welcome_credits` fails (DB error), the signup fails — better to retry signup than to have a user with an org but zero credits. Both callers propagate `{:error, error}` from the `after_action` hook / controller.

- **No migrations, no types.ts churn.** No schema changes (Wallet + CreditTransaction already exist). Billing domain is not JSON:API-exposed, so no OpenAPI spec impact.

## Scope

| File | Change |
|------|--------|
| `accounts.ex` | `provision_personal_org/1` → return `{:ok, org, created?}`; update bang variant |
| `billing/operations.ex` | Add `grant_welcome_credits/1` |
| `billing.ex` | Add `defdelegate grant_welcome_credits/1` |
| `identity/changes/provision_personal_org.ex` | Pattern-match `{:ok, org, created?}`; grant when `created?` |
| `auth_controller.ex` | `find_or_create_dev_user`: use non-bang variant, check `created?` |
| `config/config.exs` | `config :flux_vale, :welcome_credit_amount, 300` |
| `config/runtime.exs` | Prod env override from `WELCOME_CREDIT_AMOUNT` |
| `test/.../billing_test.exs` | Test `grant_welcome_credits/1` |
| `test/.../provisioning_test.exs` | Update pattern matches for 3-tuple return; add welcome-credit integration test |

## Validation
- `MIX_ENV=test mix ash.migrate` (no new migrations expected — verify none generated)
- `mix test test/flux_vale/domains/billing/` green
- `mix test test/flux_vale/domains/accounts/provisioning_test.exs` green
- `MIX_ENV=test mix coveralls.json` — no coverage drop vs main
- `mix lint.ci` + `mix dialyzer` clean
- `npm run generate-types` — no `types.ts` diff (billing not JSON:API exposed)

## References
- Foundation: `fluxvale-bzf.1` — `apps/platform/lib/flux_vale/domains/billing/`
- Hook point: `apps/platform/lib/flux_vale/domains/accounts.ex` (`provision_personal_org/1`)
- OIDC change: `apps/platform/lib/flux_vale/domains/identity/changes/provision_personal_org.ex`
- Dev-login: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex` (`find_or_create_dev_user`)
- Test patterns: `test/flux_vale/domains/billing/billing_test.exs`, `test/flux_vale/domains/accounts/provisioning_test.exs`

## Completion
- **Status:** Closed (CI green, awaiting engineer review)
- **Claimed at:** 2026-07-10
- **PR:** https://github.com/fluxvale/fluxvale/pull/276 — CI all green
- **Outcome:** Added `Billing.grant_welcome_credits/1` + `provision_personal_org` `created?` flag; wired into both OIDC and dev-login signup paths; configurable amount via `:welcome_credit_amount` (default 300 = $3.00 USD, per epic-level 1 credit = 1 USD cent convention).
