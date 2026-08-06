# beads Task: 06h — Stop-with-storage-only billing

## Goal

Meter pod storage independently of running state, so a **stopped** pod keeps
accruing storage charges (the PVC still exists) while CPU/RAM metering stops —
matching Pikapods/RepoCloud parity and unblocking the "stop and pay only for
storage" landing-page claim.

## Context

Discovered during the `fluxvale-a3l` landing-page repositioning. Today a single
`running_since` anchor drives all three metering dimensions
(`operations.ex:334` `compute_hours/3`). On stop, `SetRunningSince`
(`set_running_since.ex:44`) clears `running_since` after a best-effort final
settle, and the `:settle_usage` trigger is scoped `where status == :running and
not is_nil(running_since)` (`pod.ex:126`) — so once stopped, **nothing** meters
storage. Result: we undercharge and cannot advertise stop-with-storage-only.

Scope decision (this session): **one PR for the backend metering fix**; the
backend layers (field + two-anchor math + stopped-pod trigger) are interdependent
and must land atomically — a plumbing-only intermediate PR would accrue an
unsettled storage lump fired on restart. **Landing-page + Refund Policy copy
(item 5 of the issue) is deferred** to a follow-up task (different app, zero
coupling, gated on "once shipped").

## Decisions

- **New `storage_metering_since` attribute** on Pod (`:utc_datetime_usec`,
  nullable). Persisted across stop/start; cleared only on teardown (which
  hard-deletes the row). Migration + snapshot via `mix ash.codegen`. Follow the
  AGENTS.md `pods` nullable-drift rules when reviewing codegen output.
- **Two-anchor metering split** in `Operations`:
  - CPU/RAM hours from `[running_since, period_end]` (unchanged while running;
    zero while stopped since `running_since` is nil).
  - Storage hours from `[storage_metering_since, period_end]`.
  - `settle_pod/1` re-reads **both** anchors under the existing advisory lock;
    settles whenever either is non-nil and elapsed > 0. Returns
    `%{period_end:, usage_record:, settled_anchors: [...]}` so the caller knows
    which anchors to advance.
  - `usage_for/3` (public, used by `bzf.6` invoices) stays single-interval — it
    already takes explicit `period_start/period_end`; the split lives in
    `settle_pod`/`compute_hours` internals.

- **`SetRunningSince` extended** to manage `storage_metering_since` (it is the
  single anchor manager, on `:update_status`):
  - Entering `:running` from non-running: set `running_since = now` AND
    `storage_metering_since = now` **only if currently nil** (first-ever deploy).
    On restart-from-stopped, `storage_metering_since` is non-nil → left intact
    (storage billing continues unbroken across the stop).
  - Leaving `:running` (`→ stopped | error | pending`): best-effort final settle
    (now CPU/RAM + storage), clear `running_since`, **keep**
    `storage_metering_since`.

- **`SettleUsage` change extended** to advance every anchor in
  `settled_anchors` to `period_end` (not just `running_since`), preserving the
  atomic deduction+advance guarantee.

- **Trigger scope widened** (single trigger, not a second one): change the
  `:settle_usage` trigger `where` to
  `status in [:running, :stopped] and (not is_nil(running_since) or not is_nil(storage_metering_since))`.
  Reuses the existing action/queue/`metering` worker. The
  `bypass AshOban.Checks.AshObanInteraction` policy (`pod.ex:476`) already
  covers it — no policy change needed.

- **`compute_hours` signature** changes (takes the two anchors, or the pod plus
  the resolved anchors). Callers in scope: `settle_window` only. Keep the
  ceiling-rounding `compute_credits/1` unchanged.

- ⚠️ **No live server execution** — all local/test. Oban runs in `:inline` test
  mode, so the widened trigger executes synchronously in tests.

## Automated review (PR #327) — findings & decisions

- **`:error` pods bill storage (applied):** the reviewer noted the widened
  trigger originally covered only `:running`/`:stopped`, so an errored pod's PVC
  accrued unbilled. Trigger `where` now includes `:error` — consistent with the
  rationale that storage accrues while the PVC exists, regardless of pod health.
  A pod that errors without ever running has `storage_metering_since == nil`, so
  the trigger guard excludes it anyway.
- **`period_start` recomputability (applied + documented limitation):** after a
  restart the two anchors diverge (`running_since` resets, `storage_metering_since`
  persists), so a single `period_start` can't bound both intervals for the
  `usage_for/3` recompute invariant. The **deducted credits are always correct**;
  only the audit-record recompute-ability is affected, and only in the ≤15-min
  post-restart window, for the unbuilt `bzf.6`. `period_start` now bounds the
  CPU/RAM interval (dominant dimension) when running → CPU/RAM recomputes
  exactly; storage recomputes exactly for the stopped case; the narrow
  divergent post-restart window leaves storage_hours slightly under-recomputed.
  Revisit (e.g. a `storage_period_start` column or per-interval rows) when
  `bzf.6` invoices land.

## References

- `apps/platform/lib/flux_vale/domains/billing/operations.ex` (`compute_hours/3`
  :334, `settle_pod/1` :148, `settle_window` :167, `usage_for/3` :190)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
  (`:settle_usage` trigger :122-129, `:settle_usage` action :334, `:stop`/:start`
  :388/:416, `running_since` attr :599, `bypass` policy :476)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/set_running_since.ex`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/settle_usage.ex`
- `apps/platform/AGENTS.md` — Pod lifecycle (ozu), `pods` nullable-drift codegen rules
- Related: billing epic `fluxvale-bzf` (`.4` metering); landing-page `fluxvale-a3l`

## Validation

- `mix ash.codegen add_storage_metering_since` → migration + snapshot; strip the
  unrelated `cluster_id`/`port`/`image` nullable drift; keep the new column's
  snapshot with the three guardrail cols still `allow_nil?: false`.
- Tests (`MIX_ENV=test mix test`, Oban `:inline`):
  - **Regression:** a running pod with `storage_metering_since == running_since`
    bills identically to today.
  - **Stop-then-wait-then-restart:** during stop, CPU/RAM accrue nothing,
    storage accrues; on restart storage billing continues (no lump beyond the
    owed stopped-interval charge, settled periodically while stopped).
  - **Stopped-pod periodic settle:** trigger fires for a `:stopped` pod with
    non-nil `storage_metering_since`; posts a storage-only `:usage` uncredit and
    advances `storage_metering_since`.
  - Both anchors advance together under the advisory lock (no double-charge vs a
    concurrent stop transition).
- `MIX_ENV=test mix coveralls.json` green; `mix lint.ci` green.
- Follow-up (separate task, post-merge): landing-page + Refund Policy copy.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Merged via:** PR #327
- **Outcome:** Added `storage_metering_since` anchor + two-anchor metering split + stopped-pod `:settle_usage` trigger so storage keeps billing while a pod is stopped. `operations.ex` at 100% coverage; landing-page copy deferred to a follow-up.
