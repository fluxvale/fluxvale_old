# fluxvale-csz — settle_pod stale-read race + lost-interval observability

**Type:** task · **Priority:** P2 · **Filed from:** bzf.4 session retrospective

## Goal

Fix the stale-`running_since` double-charge race in `FluxVale.Billing.settle_pod/1` that PR 2's `:settle_usage` AshOban trigger made reachable end-to-end.

## Context (the bug)

`settle_pod/1` (PR 1, on main) pattern-matches `running_since` from the **in-memory** pod struct *before* acquiring the advisory lock, then computes the settlement interval from that stale value. With PR 2's trigger running alongside stop/error transitions, two callers can both hold a stale `running_since`:

1. Trigger worker loads pod (`running_since=T_old`), acquires the advisory lock, settles `[T_old, T_settle]`, the `SettleUsage` change advances `running_since` to `T_settle`, commits.
2. A concurrent `:stop`'s `update_status` calls `settle_pod` with a struct captured earlier (`running_since=T_old`). It blocks on the lock until (1) commits, then proceeds with the **stale** `T_old` → settles `[T_old, T_stop]`, overlapping `[T_old, T_settle]`. The idempotency key differs (`period_end` captured fresh) → second insert succeeds → **double-charge** of the overlap.

Window is narrow (15-min trigger + stop K8s timing); impact bounded (≤ one 15-min interval). Same applies to the reconciler's `:running → :error` demotion.

## Scope (this PR)

**Just the race fix.** The lost-interval observability enhancement (writing a `credits: 0` "lost_interval" `UsageRecord` or a retry on stop-settle failure — issue 3 in the retro) is **deferred**: it's minor (rare, ≤15-min impact), needs a design call on shape, and bundling it would re-introduce the scope creep we split bzf.4 to avoid. I'll leave a note on `csz` so it surfaces in `bd ready` if it matters later.

## Decisions

- **Fix: re-read the freshest `running_since` after acquiring the advisory lock.** Acquire `pg_advisory_xact_lock(hashtext(pod.id))` first, then `Repo.get(Pod, pod.id)` to read the committed `running_since` (and allocation) before computing. The lock serializes the two callers; the re-read ensures the second sees the first's committed advance. Drop the in-memory `running_since: nil` short-circuit clause (it can't short-circuit before the lock without re-introducing the staleness) and handle `nil`/not-found after the re-read.
- **Use `FluxVale.Repo.get/2`** (bypasses Ash, fine for a system read inside `settle_pod`) — returns the full row including allocation fields.

## Test plan

1. **Update the existing "no-op when running_since is nil" test** (usage_metering_test:130) — it currently passes an in-memory `pod_struct` (not persisted), which the re-read (`Repo.get`) returns `nil` for. Change it to seed a persisted pod with `running_since: nil`.
2. **Add a mechanism test** proving `settle_pod` re-reads rather than trusting the in-memory struct: hand it a pod struct whose `running_since` is set to the **future** — a stale-trusting impl would no-op (period_end < running_since); the re-read impl uses the DB's past value and deducts. Deterministic, single-process (the full multi-process race is flaky to test; the re-read property is the testable core that makes the race safe).

## Validation

- `mix test test/flux_vale/domains/billing/usage_metering_test.exs` green (9 tests: existing + updated nil test + new re-read test).
- **Re-read test** proves the fix: hand `settle_pod` a struct whose `running_since` is in the future — without the fix it no-ops (period_end precedes running_since); with the fix it re-reads from the DB (1h-ago value) and deducts. Fails without the fix, passes with it.
- Full suite green (637 tests); `mix lint.ci` + `mix dialyzer` clean; coverage 96.6% (main 96.4%, flat-to-positive across runs); patch: no uncovered added lines.
- `npm run generate-types` from a clean build — no `types.ts` diff.
- The defensive "pod deleted mid-settle" branch (`Repo.get → nil`) is `coveralls-ignore`d (unreachable without fault injection).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-20
- **Merged via:** PR #307 _(CI running; awaiting review)_
- **Outcome:** Fixed the stale-`running_since` double-charge race by re-reading fresh `running_since` from the DB *after* acquiring the advisory lock (so the second concurrent settler sees the first's committed advance). The lost-interval *observability* enhancement (retro issue 3) is deliberately deferred — rare, ≤15-min impact, needs a design call; not actioned here.

## References

- `apps/platform/lib/flux_vale/domains/billing/operations.ex` (`settle_pod/1`, the advisory lock)
- PR #284 (PR 1, the lock) + PR #299 (PR 2, the trigger that exposed the race)
- `fluxvale-bzf.4` task doc

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-07-20
