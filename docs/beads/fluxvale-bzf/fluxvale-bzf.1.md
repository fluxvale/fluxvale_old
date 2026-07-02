# fluxvale-bzf.1 — Billing foundation: per-User Wallet + Credit/Ledger (Account-migration-ready)

**Type:** task · **Priority:** P0 · **Parent:** `fluxvale-bzf` · **Depends on:** —

## Goal
Establish the `FluxVale.Billing` domain with a Wallet + Credit-ledger model attached to User today, but designed to migrate to Account/Org later without a rewrite. **Enabler** for `bzf.2`, `bzf.3`, `bzf.4`.

## Decisions
- **Per-User now, Account-ready later:** introduce a `Wallet` (owner association = User today) holding a balance, and an immutable `CreditTransaction` ledger (credit/uncredit, idempotency key). When Account/Org is introduced, repoint the Wallet owner to Account — credits are never hardwired to `user_id`.
- New Ash domain `FluxVale.Billing`, registered alongside Identity/Catalog/Infrastructure.

## Scope
- Migrations: `billing_wallets`, `billing_credit_transactions`.
- Ash resources: `Wallet` (balance aggregate), `CreditTransaction` (typed, idempotency key, reason).
- Policies: actor reads own wallet; service actions post credits.
- Domain registration in `config.exs`.
- **Out of scope:** Dodo integration (`bzf.3`), metering (`bzf.4`), welcome policy (`bzf.2`).

## Validation
- Create wallet → post credit/uncredit → balance correct.
- Duplicate idempotency key does not double-post.
- Tests green; domain compiles.

## References
- `domains/catalog.ex`, `domains/infrastructure.ex`; `identity/resources/user.ex`.

## Completion
- [ ] _to be filled on completion_
