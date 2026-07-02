# fluxvale-bzf.4 — Usage metering: allocation-based (CPU+RAM+storage hours) + spend-deduct

**Type:** task · **Priority:** P1 · **Parent:** `fluxvale-bzf` · **Depends on:** `fluxvale-bzf.1`

## Goal
Record usage as cpu-hours, ram-hours, and storage-hours derived from Pod allocation × running time, and deduct spend from the wallet.

## Decisions
- **Allocation-based metering across all three dimensions** (confirmed). Allocation already present on Pod (`cpu_cores`/`memory_mb`/`storage_gb`); running time derivable from status transitions (`status_transition.ex`). No K8s metrics client needed.
- Configurable rate table: credits per cpu-hour / ram-hour / storage-hour.

## Scope
- `UsageEvent`/`UsageRecord` resource: cpu-hours/ram-hours/storage-hours per pod per period.
- Running-hours derivation from Pod status transitions (hook on transition OR periodic sampler — pick one, document decision).
- Periodic closeout (Oban job / scheduled task): usage × rate → spend `CreditTransaction` deducting from wallet.
- Rate config (per-dimension, configurable).
- Tests: pod running N hours → correct three-dimension hours → balance decremented by rate×hours.

## Validation
- A running pod for a known duration produces correct cpu/ram/storage-hours and the expected deduction.

## References
- Foundation `bzf.1`; `infrastructure/resources/pod.ex`, `pod/status_transition.ex`.

## Completion
- [ ] _to be filled on completion_
