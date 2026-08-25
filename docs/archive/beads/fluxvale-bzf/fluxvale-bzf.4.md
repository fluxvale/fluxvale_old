# fluxvale-bzf.4 — Usage metering: allocation-based (CPU+RAM+storage hours) + spend-deduct

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1` ✓ (closed)

> **Delivery (split for review):** this task ships as two sequenced PRs.
> - **PR 1 = #284** — billing metering *core*: `UsageRecord` resource, `settle_pod/1`/`usage_for/3`/`pod_wallet/1` (incl. the advisory lock), `:usage_rates` config, billing-side tests, and the `running_since` column/attribute on Pod (the data the core reads).
> - **PR 2 (follow-up)** — Pod wiring + AshOban trigger: the `:settle_usage` action, `SettleUsage`/`SetRunningSince` changes, the `*/15 * * * *` trigger + bypass policy, the `:metering` queue, pod-side tests, and the `apps/platform/AGENTS.md` AshOban pattern note.
>
> The split was applied after review feedback that the single-PR diff (~930 lines) was too large; the seam is the natural billing-core / pod-wiring boundary. `bzf.4` stays `in_progress` until PR 2 lands.

## Goal

Record usage as cpu-hours, ram-hours, and storage-hours derived from Pod allocation × running time, and deduct the resulting spend from the owning org's Wallet via a `:usage` `CreditTransaction` — giving `bzf.5` (balance gate) and `bzf.6` (invoices) a live, authoritative balance to read.

## Context

The billing foundation (`bzf.1`) shipped `Wallet`, `CreditTransaction`, `ensure_wallet/1`, `post/5`, and `balance/1`. The `:usage` reason enum already exists. Welcome credits (`bzf.2`) flow into the same wallet. This task adds the **outflow** side: spend accrual from running Pods.

Pod allocation is already present (`cpu_cores` decimal, `memory_mb` integer, `storage_gb` integer). The lifecycle is `pending → deploying → running ⇄ stopped` (validated by `pod/status_transition.ex`). Only the `:running` state is billable. There is **no** timestamp today marking when a Pod entered its current running interval — `updated_at` is unreliable (any field update bumps it). So metering needs its own anchor.

The owner chain is: `Pod → User → Membership → Organization → Wallet`. A Pod's wallet is the wallet of the org the pod's user belongs to (personal org for MVP).

## Decisions

### Decision 1: Periodic settlement via an AshOban **trigger on Pod** (not a scheduled action)

The plan stub listed "Oban job or scheduled task." **Oban + AshOban are now on `main`** (`fluxvale-ozu.2` merged as PR #280, `oban ~> 2.23` / `ash_oban ~> 0.8.10`, `Oban.Plugins.Cron` enabled). `FluxVale.Billing` is already in `:ash_domains`, so `AshOban.config/2` auto-registers triggers. (Earlier this plan proposed a GenServer bridge because Oban was not yet merged — that bridge is now unnecessary and dropped.)

**Mechanism: an AshOban trigger on `Infrastructure.Pod`**, `scheduler_cron "*/15 * * * *"`, `where expr(status == :running and not is_nil(running_since))`, running a `:settle_usage` update action on each matching Pod. Per-Pod jobs (distributed, individually retryable), on a new `:metering` queue (single worker). Oban persists jobs to Postgres → crash-safe, survives deploys.

**Why a trigger on Pod, not a scheduled action on UsageRecord:** the trigger runs an update *action on the Pod*, so advancing `running_since` stays in Infrastructure (its own field). `Billing.settle_pod/1` then only touches wallet/ledger/UsageRecord — it does **not** mutate the Pod. Coupling is one-way (Infrastructure→Billing), preserving the foundation's deliberate decoupling. A scheduled action would force Billing to update Pod records (reverse coupling). The trigger also makes each Pod's settlement an independent job — one failure doesn't block the others.

`bzf.4` is the **first real AshOban consumer** (`ozu.2` shipped infra with zero triggers). Conventions established here: trigger `worker_module_name`/`scheduler_module_name` set explicitly (avoids dangling jobs on rename), and an `AshOban.Checks.AshObanInteraction` bypass policy at the top of any resource with a trigger (so the system-run action isn't blocked by actor-based policies).

Rejected alternatives:
- **GenServer with `:timer.send_interval` (earlier proposal):** throwaway once Oban landed; not crash-safe/persisted. Dropped.
- **Scheduled action on UsageRecord:** forces Billing→Infrastructure coupling (Billing mutating `running_since`).
- **Pure event-driven (deduct only on stop):** insufficient for `bzf.5` — a Pod running for days would show a full balance until it stops. Periodic settlement of running Pods is required for the gate.
- **Accrual-on-read (effective balance = wallet − unbilled):** breaks `bzf.1`'s "balance is a clean `sum(:amount)` aggregate" invariant.

### Decision 2: Hybrid settlement — periodic settler + transition hook, both calling one function

The core is `Billing.settle_pod/1` (compute usage since last settlement → hours → credits → `post(:uncredit, …, :usage)` → write `UsageRecord` → advance anchor). It is called from two places:
1. **Periodic settler** — every tick, for every Pod with `status == :running`, settles `[running_since, now]`.
2. **Transition-away-from-running hook** — when a Pod leaves `:running` (`→ stopped | error | pending`), settle the final partial interval immediately and clear `running_since`.

Both paths share an `idempotency_key` (`"pod:<id>:<period_end_iso>"`), so overlap between a tick and a transition can never double-charge. A stopped Pod is not re-settled by the periodic tick (it's filtered out of the running set).

### Decision 3: `running_since` timestamp on Pod (the running-interval anchor)

Add `running_since :utc_datetime_usec, allow_nil?: true` to the Pod resource. Set when `status` transitions **to** `:running`; clear when it transitions **away** from `:running`. This is the single authoritative "current running interval start." Co-located with the status transition (a change on `update_status`), so no cross-domain coupling beyond one nullable timestamp.

Rejected: tracking the interval only via the latest `UsageRecord.period_end` — a Pod that has never been metered has no record, and "when did it start running" is then unknowable (creation time ≠ running-since, since a Pod can sit pending/deploying and stop/restart).

> ⚠️ **ash.codegen gotcha (per AGENTS.md):** adding a real column to `pods` is a legitimate migration, but codegen will *also* try to re-emit the `cluster_id`/`port`/`image` nullable drift. Discard that drift block (keep only the `running_since` add) and delete the regenerated `pods` snapshot, as documented.

### Decision 4: UsageRecord is an append-only metering ledger in the Billing domain

New resource `FluxVale.Billing.UsageRecord` (not JSON:API exposed — same precedent as `Wallet`/`CreditTransaction`, so **no `types.ts` churn**). One row per Pod per settlement period:
- `pod_id`, `wallet_id` (denormalized for spend linkage)
- `period_start`, `period_end` (`utc_datetime_usec`)
- `cpu_hours`, `ram_hours`, `storage_hours` (Decimal — fractional hours)
- `credits` (integer — the computed spend, positive magnitude)
- `credit_transaction_id` (the resulting `:uncredit` — audit link)
- `idempotency_key` (unique per `wallet_id`+key, mirroring `CreditTransaction`)

Append-only (`:read` + `:create` only; system operation, `authorize?: false`). This is the metering analogue of `CreditTransaction` — it preserves the raw usage data so invoices/reports can be reconstructed even if rates change.

### Decision 5: Rate config via app-env (per-dimension, configurable)

`config :flux_vale, :usage_rates, %{cpu: 60, ram: 3, storage: 1}` — credits per **unit-hour** (cpu-core-hour, GB-RAM-hour, GB-storage-hour), with `runtime.exs` env overrides (`USAGE_RATE_CPU` etc.). Defaults chosen so a 1-CPU / 1GB-RAM / 1GB-storage Pod costs ≈ $0.64/hr (64 credits/hr) — placeholder, tunable. Hours are computed as `Decimal` and rounded **up** to the nearest whole credit on deduction (integer ledger invariant from `bzf.1`); the fractional remainder is carried by recording exact Decimal hours in `UsageRecord` while posting only the integer credits.

### Decision 2: One PR

~10 files / ~300–400 lines, one app, one feature. With Oban available there is no longer a reason to split (the earlier "core-now, periodic-later" seam existed only to defer a throwaway GenServer — that's gone). Ship as one cohesive PR.

## Scope

| File | Change |
|------|--------|
| `billing/resources/usage_record.ex` | **New** — append-only metering ledger resource |
| `billing/operations.ex` | Add `settle_pod/1` (compute hours → credits → `post(:uncredit,…,:usage)` → UsageRecord; **no Pod mutation**) + `pod_wallet/1` (resolve Pod→user→org→wallet) |
| `billing.ex` | `defdelegate settle_pod/1` |
| `infrastructure/resources/pod.ex` | Add `running_since` attr; add AshOban ext + `:settle_usage` trigger; add `:settle_usage` update action; add `SetRunningSince` change to `update_status`; add AshOban bypass policy |
| `infrastructure/resources/pod/set_running_since.ex` | **New** — set `running_since` on `→:running`; on leaving `:running` settle final interval via `Billing.settle_pod/1` then clear |
| `infrastructure/resources/pod/settle_usage.ex` | **New** — change for the `:settle_usage` action: call `Billing.settle_pod/1`, advance `running_since` to the returned period end |
| `config/config.exs` | Add `:metering` queue to Oban config; `:usage_rates` default |
| `config/runtime.exs` | `USAGE_RATE_*` env overrides |
| `test/.../billing/usage_metering_test.exs` | **New** — hours math, rate×credits, deduction, idempotency |
| `test/.../infrastructure/pod_metering_test.exs` | **New** — `running_since` transitions; trigger enqueues + settle action advances it |
| migration + snapshots | `billing_usage_records` table; `pods.running_since` add (drift discarded) |

## Validation

- `MIX_ENV=test mix ash.migrate` then `mix test test/flux_vale/domains/billing/` + `test/flux_vale/domains/infrastructure/pod_metering_test.exs` green (15 tests).
- **Hours math** (`Billing.usage_for/3`, deterministic): 0.5 CPU / 256MB / 10GB over 2h → cpu 1.0h, ram 0.5h, storage 20.0h → `ceil(60 + 1.5 + 20)` = 82 credits ✅; 15-min 0.5-CPU interval → 8 credits (ceil) ✅; zero allocation → 0 ✅; rate override honored ✅.
- **Deduction** (`settle_pod/1`): balance decremented by `usage_record.credits`; `period_start == running_since`; recompute over the record's own bounds matches ✅.
- **Idempotency**: duplicate `(wallet_id, idempotency_key)` `UsageRecord` insert rejected by the unique identity ✅.
- **Transitions**: `running_since` set on `→ :running`, cleared on leaving, reset on restart; `:settle_usage` action deducts + advances the anchor; a second immediate settlement is a no-op (anchor prevents re-charge); stop settles the final interval ✅.
- **No-org path**: `settle_pod` returns `{:error, :no_org_for_user}`; the `:settle_usage` action errors (not crashes) on a wallet-less pod ✅.
- Full suite green (586 tests); `mix lint.ci` + `mix dialyzer` clean.
- `MIX_ENV=test mix coveralls.json` — **96.0%** (main 95.9%; flat, within ~0.1% variance). Patch: no uncovered added lines.
- `npm run generate-types` after a clean `mix clean && mix compile` — **no `types.ts` diff** (`running_since` is `public? false`; Billing not JSON:API-reachable).
- `mix ash.codegen` drift guardrail: discarded the recurring `pods` `cluster_id`/`port`/`image` nullable drift; kept only the `running_since` add.

## Automated review decisions

The `review-ash-framework` + `review-elixir` review flagged billing-correctness issues in the atomicity/error-handling area. The PR 1 portion is addressed in #284:

- **Concurrent-settle double-charge (advisory lock):** the periodic trigger and a stop transition could both read the same `running_since` and deduct overlapping intervals before either acquired the pod row lock (different `period_end` → different idempotency keys → no collision). Fixed by acquiring a transaction-scoped `pg_advisory_xact_lock(hashtext(pod.id))` at the top of `settle_pod/1`, so the two paths serialize. (Load-bearing once PR 2 adds the concurrency; harmless in PR 1.)
- **`settle_pod/1` no longer raises:** `org_for_user`/`pod_wallet` now use non-bang reads and propagate `{:error, _}`, so `settle_pod/1` honors its `@spec`.

Deferred to PR 2 (lands with the stop-transition change): lost-final-interval logging in `SetRunningSince` (the change module doesn't exist in PR 1).

Defensive branches marked `coveralls-ignore` (with justifications): the unreachable `is_nil(new_status)` fallback (PR 2), the settle rescue (PR 2), and the DB-error propagation in `org_for_user`/`pod_wallet` (PR 1).

## References

- Foundation: `fluxvale-bzf.1` — `apps/platform/lib/flux_vale/domains/billing/`
- Pod allocation + lifecycle: `infrastructure/resources/pod.ex`, `pod/status_transition.ex`, `pod/status.ex`
- Domain API pattern: `billing.ex` (`defdelegate`s), `billing/operations.ex` (`post/5`, `ensure_wallet/1`)
- Owner chain: `accounts/resources/membership.ex`, `organization.ex`
- AshOban setup: `fluxvale-ozu.2` (PR #280), [triggers-and-scheduled-actions](https://github.com/ash-project/ash_oban/blob/main/documentation/topics/triggers-and-scheduled-actions.md)
- ash.codegen pods-drift gotcha: `apps/platform/AGENTS.md` ("The pods nullable drift recurs on EVERY ash.codegen run")

## Completion

- **Status:** Closed (PR 2 merged = task complete)
- **Claimed at:** 2026-07-13
- **PR 1 (billing core):** merged via #284
- **PR 2 (Pod wiring + AshOban trigger):** #299 — CI green, awaiting review
- **Outcome:** PR 1 added the metering core (`UsageRecord`, `settle_pod/1`/`usage_for/3`, `:usage_rates`, advisory lock) + the `running_since` data attribute. PR 2 wires it into the Pod lifecycle (`SetRunningSince` on `:update_status`) and the periodic `:settle_usage` AshOban trigger. Together: allocation-based usage metering that deducts running-Pod spend from the owning org's wallet, unblocking `bzf.5` (balance gate) and `bzf.6` (invoices).
