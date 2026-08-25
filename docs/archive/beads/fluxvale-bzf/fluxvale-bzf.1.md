# fluxvale-bzf.1 — Billing foundation: Wallet + Credit/Ledger (Account-migration-ready)

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-ge3.2` ✓ (closed)

## Goal
Establish the `FluxVale.Billing` domain with a Wallet + Credit-ledger model attached to an **Organization**, so team/B2B accounts can be added later without a rewrite. This is the enabler for `bzf.2` (welcome credits), `bzf.3` (Dodo Payments), `bzf.4` (usage metering), and `bzf.7` (billing frontend).

## Context
Billing is greenfield. The Accounts epic (`fluxvale-ge3`) shipped the ownership foundation: every user gets a personal `Organization` at signup, and the Wallet's owner is that Organization — not the User. This is the "account-migration-ready" design: a team org is just another Organization, so the model never needs a User→Account wallet migration.

This task adds:
- A new Ash domain `FluxVale.Billing`, registered in `config.exs` alongside Identity/Catalog/Infrastructure/Accounts.
- Two resources: `Wallet` (1:1 with an org, holds a balance) and `CreditTransaction` (an immutable, append-only ledger entry).
- A domain API the rest of the billing epic calls: `ensure_wallet/1` and `post/4` (idempotent credit/uncredit).
- No JSON:API exposure yet (backend model only — matches the `Accounts` domain precedent). Types/routes land when a consumer (the billing frontend) needs them.

**Out of scope:** Dodo integration (`bzf.3`), usage metering (`bzf.4`), welcome-credit policy (`bzf.2`), balance gate (`bzf.5`), frontend (`bzf.7`).

## Decisions

- **Wallet owner = Organization** (corrected from the original "per-User" plan after `ge3` shipped). `Wallet belongs_to :organization`. One wallet per org (`unique_org` identity).
- **Credit unit: integer credits.** Money must never be floats. A credit is the atomic unit; if fractional precision is needed later (fractional cpu-hours), either define a sub-unit or migrate the column to `Decimal` — the API surface stays integer.
- **Not double-entry — a funding-dimension ledger.** Evaluated double-entry bookkeeping and rejected it for the MVP: FluxVale will always use a Merchant of Record (Dodo now, any successor later), so the MoR owns the fiat/tax/GAAP accounting. FluxVale's internal ledger is a *product* mechanism (credit metering + deploy gating), not the company general ledger — there is no realistic path to needing GAAP-grade internal books. Instead, the ledger is *internally consistent the way double-entry is*: every posting records a funding `reason` (the source/sink dimension), so credits can't appear from nowhere and the books are reconcilable. The raw movement data is preserved, so a future reinterpretation as full double-entry (if a real driver ever appears) is a tooling exercise, not a data migration.
- **Ledger shape: signed `amount` + `type` enum + `reason` (funding dimension).**
  - `amount`: **signed** integer — positive for `:credit` (adds to balance), negative for `:uncredit` (removes). Makes `balance` a plain `sum(:amount)` aggregate (bulletproof).
  - `type`: enum `:credit | :uncredit` — honors the issue's "typed credit/uncredit" spec and enables clean filtering. Validated to be sign-consistent with `amount` (defense-in-depth).
  - `reason`: enum `:welcome | :purchase | :usage | :refund | :adjustment` — the funding dimension (where credits came from / went to).
- **Idempotency:** `idempotency_key` is an optional string. When present, a unique identity `(wallet_id, idempotency_key)` prevents double-posting (critical for webhook retries in `bzf.3` and idempotent metering in `bzf.4`). System-initiated postings (e.g. welcome credits) may omit it.
- **Policies** (mirror the `Membership` system-operation precedent):
  - Wallet read: `authorize_if relates_to_actor_via([:organization, :members])` — an actor may read a wallet for an org they belong to.
  - Wallet create / CreditTransaction create: `forbid_if always()` — actor-driven posting is forbidden; the billing system posts credits with `authorize?: false` (welcome credits, payment webhook, metering).
- **No stored/cached balance column for MVP.** Balance is a live aggregate (always correct, no concurrency bugs). `bzf.4` (usage metering) may add a denormalized cached balance if hot-path read/metering frequency demands it.
- **No JSON:API exposure yet** — backend model only (matches `Accounts`).

## Scope
- New domain `FluxVale.Billing` + registration in `config/config.exs`.
- `Wallet` resource: `belongs_to :organization`, `:balance` aggregate, `unique_org` identity, policies.
- `CreditTransaction` resource: `belongs_to :wallet`, `amount`, `type` enum, `reason` enum, `idempotency_key`, immutable (no update/destroy actions), `(wallet_id, idempotency_key)` unique identity.
- Domain API: `ensure_wallet(org)` (idempotent create-or-fetch) and `post(wallet, type, amount, reason, opts)` (idempotent ledger post).
- Migrations via `mix ash.codegen` for `billing_wallets` + `billing_credit_transactions`.
- Unit tests: balance computation; idempotent post; duplicate key does not double-post; policies (actor reads own org wallet, cannot post).

## Validation
- `MIX_ENV=test mix ash.migrate` then `mix test test/flux_vale/domains/billing/` green (21 tests).
- Full suite green via `MIX_ENV=test mix coveralls.json` (95.67% total, +2.03% vs main); `mix lint.ci` + `mix dialyzer` clean.
- Create wallet → post credit → balance increases; post uncredit → balance decreases ✅
- Duplicate `idempotency_key` for the same wallet is a no-op (returns existing, no double-post) ✅
- Policy test: actor with membership reads wallet OK; actor without membership forbidden; actor cannot post credits / create wallet ✅
- SignMatchesType validation rejects `:credit` with non-positive amount and `:uncredit` with non-negative amount ✅
- **DB-level sign guardrail**: a direct-SQL insert with a mismatched sign is rejected by the `amount_sign_matches_type` CHECK constraint ✅
- **No `types.ts` churn** — verified via clean `mix clean && mix compile` + `npm run generate-types` (billing resources not reachable from Catalog/Infrastructure).

## Automated review decisions
The `review-ash-framework` review flagged two moderate and two minor items. Decisions:

- **Sign-invariant DB guardrail (addressed):** Added a `CHECK` constraint mirroring `SignMatchesType` at the database level, so a row with a mismatched type/amount sign cannot be written even via direct SQL. Registered in the resource's `check_constraints` block so `ash.codegen` stays stable.
- **Immutability at DB level (deferred):** The ledger is append-only at the app layer (no update/destroy actions + `forbid_if always()` create policy — the standard Ash pattern). A `CREATE RULE ... DO INSTEAD NOTHING` for hard DB-level immutability was considered but deferred: it's a rarely-needed guard against direct SQL tampering, and it would complicate legitimate future operational data-fix migrations. Revisit if a real threat model emerges.
- **TOCTOU in `post/5` (deferred, data-safe now):** The idempotency pre-check is check-then-create, so a *truly concurrent* duplicate (same key, simultaneous) surfaces an error rather than returning the existing row. **The critical billing invariant — no double-posting — is guaranteed by the unique `(wallet_id, idempotency_key)` constraint**, and this behavior is already documented honestly in the code. The ergonomic "return-existing-on-conflict" refinement is deferred to `bzf.3`, whose webhook-retry concurrency model will be concrete then. Note webhook retries are normally sequential (retry-after-failure), so true overlap is rare.

## References
- Parent epic: `fluxvale-bzf`
- Prerequisite (done): `fluxvale-ge3` — `apps/platform/lib/flux_vale/domains/accounts/`
- Domain patterns: `domains/accounts.ex`, `domains/catalog.ex`, `domains/infrastructure.ex`
- Owner resource: `domains/accounts/resources/organization.ex`
- System-operation policy precedent: `domains/accounts/resources/membership.ex` (`forbid_if always()` + `authorize?: false`)
- Enum precedent: `domains/accounts/resources/membership/role.ex`
- Test helper: `test/support/data_case.ex` (`build_user/1`)
- Test pattern: `test/flux_vale/domains/accounts/provisioning_test.exs`

## Completion
- **Status:** Closed (awaiting engineer review)
- **Claimed at:** 2026-07-09
- **PR:** https://github.com/fluxvale/fluxvale/pull/269 — CI green, automated review APPROVED, awaiting review
- **Merged via:** _—_
- **Outcome:** Added `FluxVale.Billing` domain with Wallet (per-org, live `sum` balance) + immutable CreditTransaction ledger (signed amount, type, funding-dimension reason, idempotency key, DB-level sign CHECK constraint), and domain API `ensure_wallet/1` + `post/5`. Foundation for `bzf.2`–`bzf.7`.
