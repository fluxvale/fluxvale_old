# fluxvale-bzf — Phase 1.5: Billing & Payments

**Type:** epic · **Priority:** P1 · **Status:** OPEN (blocked on `fluxvale-i2q`)
**Parent:** — · **Children:** 8 (`bzf.1`–`bzf.8`)

## Goal
Native credit-based billing using Dodo Payments (Merchant of Record): welcome credits on signup, allocation-based usage metering (CPU + RAM + storage), buy-credits, and invoices — enough to launch revenue-first.

## Context — greenfield
Research confirmed **zero billing code** exists today. Three Ash domains (Identity/Catalog/Infrastructure); no Billing domain; no Account/Org concept. Pods attach directly to User. Resource *allocation* exists on Pod (`cpu_cores`/`memory_mb`/`storage_gb`) but there is no usage *metering*. Reusable UI primitives (`UsageMeter`, `PlanCard`, `StatCard`) exist but are unwired.

## Decisions (confirmed with engineer)
1. **Per-User billing for MVP** (B2C target), but design the Wallet/Credit model so it can later repoint to an Account/Organization without a rewrite — keep B2B potential open. Concretely: a `Wallet` (today 1:1 with User via an owner association) holds the balance; when Account/Org is introduced, the Wallet's owner becomes the Account.
2. **Allocation-based metering across all three dimensions** (cpu-hours, ram-hours, storage-hours), derivable from existing Pod allocation × running time (status transitions). No K8s metrics client needed for MVP. (Consumption-based metering is explicitly post-launch.)
3. Payment processor: **Dodo Payments** (Stripe unavailable in PH); call REST via `Req`, no SDK. Secrets via `FluxVale.Secrets`/fnox; webhook in the unauthenticated route scope.
4. **Credit denomination: 1 credit = 1 USD cent.** All billing amounts are integer USD cents (e.g. 300 = $3.00, 1000 = $10.00). Applies to wallets, welcome credits, buy-credits (`bzf.3`), usage metering (`bzf.4`), and the billing frontend (`bzf.7`). Keeps everything integer-safe, avoids floats, and is trivially human-readable (matches the Stripe cents convention).

## Sub-task Breakdown
| Issue | Task | Priority | Deps |
|------|------|----------|------|
| `bzf.1` | Billing foundation: per-User Wallet + Credit/Ledger (Account-migration-ready) | P0 | — |
| `bzf.2` | Welcome credits on signup | P1 | `.1` |
| `bzf.3` | Dodo Payments integration (buy-credits + webhook + secrets) | P1 | `.1` |
| `bzf.4` | Usage metering: allocation-based (CPU+RAM+storage) + spend-deduct | P1 | `.1` |
| `bzf.5` | Balance gate: block Pod deploy when credits exhausted | P1 | `.4` |
| `bzf.6` | Invoices & billing history + email receipt | P2 | `.3`, `.4` |
| `bzf.7` | Billing frontend (balance, buy-credits, invoices, nav) | P1 | `.1`, `.3` |
| `bzf.8` | Closeout: billing E2E on staging + docs | P2 | `.2`–`.7` |

## Dependency graph
```
.1 ─┬─> .2 ─────────────────────────────┐
    ├─> .3 ─┬─> .6                       │
    │       └─> .7                       ├─> .8
    └─> .4 ─┬─> .5                       │
            └─> .6 ──────────────────────┘
```

## Validation (epic-level)
Full billing loop on staging: signup → welcome credits → deploy pod → meter usage → balance decremented → buy credits (Dodo sandbox) → balance restored → invoice/receipt. Meets the launch definition's "billing with welcome credits".

## References
- **Unblocked.** Billing has no real networking dependency, so the prior `fluxvale-i2q` link was dropped — `bzf.1` (the P0 foundation) is ready to start now.
- Domain patterns: `apps/platform/lib/flux_vale/domains/{catalog,infrastructure}.ex`
- Secrets: `apps/platform/lib/flux_vale/secrets.ex`; `infra/secrets/fnox.toml`
- Owner model: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex`
