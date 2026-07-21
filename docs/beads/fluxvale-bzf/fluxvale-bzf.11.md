# beads Task: bzf.11 — RepoCloud-parity usage metering rates

## Goal
Replace the placeholder usage metering rates (`cpu: 60, ram: 3, storage: 1`) with rates calibrated to FluxVale's actual NetCup RS 2000 G12 cost basis and RepoCloud's published pricing: **`cpu: 0.1, ram: 0.1, storage: 0.01`** credits per unit-hour.

## Context
Part of the **Phase 1.5: Billing & Payments** epic (`fluxvale-bzf`). The placeholder rates were set during `bzf.4` (usage metering mechanism) and were never pressure-tested against actual unit economics. A cost-modeling pass against NetCup hardware + RepoCloud/PikaPods competitor pricing revealed the placeholders produce ~$600/month for a default pod vs RepoCloud's $3 — off by ~2 orders of magnitude.

This task **unblocks** `bzf.3` (Dodo Payments buy-credits flow — can't sell credits against placeholder rates) and `bzf.7` (billing frontend — can't display real prices against placeholder rates).

Precedes: `bzf.3`, `bzf.7`, `bzf.8` (closeout). Follows: `bzf.4` (metering mechanism, merged).

## Decisions

### Rates (locked in from design discussion, 2026-07-21)
- **CPU: 0.1 credits/core-h** ($0.001/core-h, $0.73/core-month)
- **RAM: 0.1 credits/GB-h** ($0.001/GB-h, $0.73/GB-month)
- **Storage: 0.01 credits/GB-h** ($0.0001/GB-h, $0.073/GB-month)

### Why these rates
- Match or beat RepoCloud at the small/mid tiers where FluxVale catalog apps live (1cpu+1GB+20GB → $2.92/mo vs RepoCloud's $3)
- Slightly overshoot RepoCloud at the largest tier (~22% over 8cpu+16GB) — defensible because (a) no FluxVale catalog app needs 8cpu/16GB, (b) per-second metering is fairer than 24/7 bundle pricing for idle apps
- 57-78% gross margin on the current NetCup RS 2000 G12 ($20/mo) assuming 16-50 catalog pods/server (RAM-bound, 4× CPU oversubscription safe because catalog workloads are predictable and mostly idle)
- Welcome credits ($3) buy ~1 month of a default pod continuous, ~2.7 months of a small pod — real trial value comparable to PikaPods' $5 credit

### Why parity (not premium)
Originally proposed a 3× RepoCloud premium (~$9-14/mo per default pod, ~80% margin). Engineer redirected to parity because the **catalog constraint removes the abuse vector** that motivated conservative density assumptions in the original analysis. With curated apps only, CPU oversubscription is safe and density jumps from ~16 to ~40-60 pods/server — making even PikaPods-parity viable. Chose RepoCloud parity over PikaPods parity for slightly more breathing room.

### Why linear metering is the right model (vs bundled tiers like RepoCloud)
- Per-second fairness: idle catalog apps (Actual Budget, Bookstack) running 8h/day cost ~32% of their 24/7 price
- Simpler UX: users see rate × usage, no tier-cliff surprises
- Easier to adjust: change one config value vs re-pricing a bundle table

### Revisit triggers (documented in ticket, not implemented here)
- Adding larger NetCup tiers (RS 4000/8000/12000)
- Adding offsite backups (PikaPods-equivalent feature)
- Adding business tier with SLA
- Pod density observed in production diverging from the 40-60/server assumption

## Scope
**Code changes — tiny:**
1. `apps/platform/config/config.exs:88-91` — replace `usage_rates: [cpu: 60, ram: 3, storage: 1]` with `usage_rates: [cpu: 0.1, ram: 0.1, storage: 0.01]`. Update the adjacent comment to reference this ticket and summarize the cost-basis rationale.
2. `apps/platform/test/flux_vale/domains/billing/usage_metering_test.exs` — the first two tests in `describe "usage_for/3 (pure math)"` (lines 38, 56) assert specific credit values that depend on the production default rates. With the new lower rates, both assertions would collapse to `credits == 1`, making the tests uninformative. Fix: add a `setup` block inside the describe that pins rates to `[cpu: 60, ram: 3, storage: 1]` for the duration of each test, with `on_exit` restore. The third test (`respects the configured rate table`, which already overrides rates) still works correctly — its try/after restores to the describe-level pinned value, then `on_exit` restores to the original production default.

**Scope correction during implementation:** the original task doc said "existing rate-override tests need no change." This was wrong — only the third test was fully insulated. The first two tests used production defaults and would have broken silently (becoming `credits == 1` trivialities). The setup-block fix keeps them meaningful and future-proof.

**Out of scope:**
- `apps/platform/config/runtime.exs:74-91` — no functional change; the env-var override mechanism stays intact. The comment is dimension-agnostic and reads correctly at the new magnitudes.
- Database migration, schema change, API surface change — none required.

## References
- Parent epic: `fluxvale-bzf`
- Ticket: `fluxvale-bzf.11` (this task)
- Predecessors: `fluxvale-bzf.4` (metering mechanism, PR merged), `fluxvale-bzf.2` (welcome credits, PR #276)
- Unblocks: `fluxvale-bzf.3` (Dodo Payments), `fluxvale-bzf.7` (billing frontend)
- Code: `apps/platform/config/config.exs`, `apps/platform/config/runtime.exs`, `apps/platform/lib/flux_vale/domains/billing/operations.ex:369` (`usage_rates/0`)
- Competitor pricing: https://repocloud.io/pricing , https://www.netcup.com/en/server/root-server , https://docs.pikapods.com/faq/account

## Validation
- ✅ `mix test test/flux_vale/domains/billing/usage_metering_test.exs` — 9 tests pass (with new setup block pinning rates for the math tests)
- ✅ `mix test test/flux_vale/domains/billing/` — 32 tests pass (welcome-credits tests use `welcome_credit_amount`, not `usage_rates`, so unaffected)
- ✅ `mix compile --warnings-as-errors` — clean
- ✅ `mix lint.ci` — clean
- ✅ `mix dialyzer` — 0 errors
- ✅ `MIX_ENV=test mix coveralls.json` — 96.57% coverage, no patch lines uncovered
- ✅ No OpenAPI types regeneration needed (no public Ash attributes changed)
- ✅ `mix format --check-formatted` — no formatting issues
- ✅ `import_config` boilerplate comment in config.exs not displaced (verified)

## Implementation notes (added during implementation)

### Type change: rates are now strings, not integers
The original placeholder rates (`60, 3, 1`) were integers. The new rates (`0.1, 0.1, 0.01`) are fractional, which `Decimal.new/1` does not accept as floats (float imprecision). Fix: store rates as strings in config.exs — `Decimal.new("0.1")` parses exactly. This required a one-line change in `runtime.exs` to stop calling `String.to_integer/1` on env-var overrides (just pass the raw string through). The existing `Decimal.new(rates[:cpu])` call in `operations.ex:362` already handles strings, integers, and Decimals via its three function clauses — no change needed there. Test overrides that use integers (`cpu: 100, ram: 10, storage: 2`) still work because `Decimal.new/1` accepts integers.

### Test insulation: pin rates in the math describe block
The first two tests in `describe "usage_for/3 (pure math)"` assert specific credit values that depend on the rate table. With the new lower default rates, both assertions would collapse to `credits == 1` (since any non-zero fractional credit ceilings to 1), making the tests uninformative. Fix: a `setup` block inside the describe pins rates to the original placeholder values `[cpu: 60, ram: 3, storage: 1]` for the duration of each test, with `on_exit` to restore the production default. The third test (`respects the configured rate table`) still works — its own try/after restores to the pinned values, then the setup's `on_exit` restores the original production default.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-21
- **Closed at:** 2026-07-21
- **Merged via:** PR #312
- **Outcome:** Replaced placeholder usage metering rates (cpu: 60/ram: 3/storage: 1, ~100-300× market) with RepoCloud-parity rates (cpu: 0.1/ram: 0.1/storage: 0.01). Config stored as strings for exact Decimal parsing; usage_metering_test.exs setup block pins rates so its specific-value assertions survive future rate changes. Yields 57-78% gross margin on NetCup RS 2000 G12 at catalog-app density and makes the $3 welcome credit worth ~1 month of default-pod runtime. Unblocks bzf.3 (Dodo Payments) and bzf.7 (billing frontend).
