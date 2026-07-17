# fluxvale-2bj — Document ozu.4 Ash learnings in platform AGENTS.md

**Source:** session-retrospective on fluxvale-ozu.4 (PR #293)
**Priority:** P3 · **Fix-layer:** AGENTS.md (`apps/platform/AGENTS.md`) · doc-only

## Goal

Capture the three recurring Ash/Pod-platform knowledge gaps that bit the ozu.4 session, so the next agent working on AshOban triggers, pods schema changes, or the Pod state machine doesn't repeat them.

## Context

Distilled from the ozu.4 retro. All three are AGENTS.md-layer (knowledge the agent didn't have), all recurring, all in `apps/platform/AGENTS.md`. One coherent batch — single-file doc PR.

## Decisions

Three additions to `apps/platform/AGENTS.md`:

1. **AshOban scheduled-trigger `updated_at` pollution** — append to the existing AshOban bullet (line 8): a scheduled trigger's action commits every run even with no attribute changes, so `update_timestamp` fires each time; `updated_at` is unusable as a staleness signal for periodic-sweep logic — track a dedicated timestamp (e.g. `deployed_at`) set by the event that starts the interval. (Evidence: ozu.4 planned a stuck-deploy timeout on `updated_at`, discovered the pollution mid-implementation, rescoped to `deployed_at`.)

2. **pods snapshot: derived-field drift vs legitimate new column** — add a second case to "The pods nullable drift recurs on EVERY ash.codegen run" (after line 473): when adding a REAL new pods column, commit a snapshot recording the new column while reverting `cluster_id`/`port`/`image` back to `allow_nil?: false` (preserve the guardrails). (Evidence: ozu.4 first deleted the whole regenerated snapshot following the unrelated-resource rule; the Ash review flagged `deployed_at` needed a snapshot.)

3. **Pod state-machine teardown transition coverage** — add a bullet on adding a status state: add the teardown/reset transitions (`<new> → :pending`, `<new> → :error`) to `@valid_transitions` and a `destroy_k8s`-from-`<new>` regression test; existing tests advance through "happy" states so teardown paths have no coverage by default. (Evidence: ozu.4 added `:starting` to destroy guards but missed `:starting → :pending`; the Ash review caught it, the local suite didn't.)

## Validation

- Doc-only: each addition states the rule, the evidence, and what would have been avoided.
- "If this note existed during ozu.4, the friction would not have occurred" holds for all three.

## References

- ozu.4 task doc: `docs/beads/fluxvale-ozu/fluxvale-ozu.4.md`
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/status_transition.ex` (transition table)
- `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex` (`:reconcile_status` trigger, `deployed_at`)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-17
- **Merged via:** PR #294 — https://github.com/fluxvale/fluxvale/pull/294
- **Outcome:** Added three AGENTS.md notes (AshOban `updated_at` pollution, real-new-pods-column snapshot handling, Pod state-machine teardown-transition coverage) so the ozu.4 friction doesn't recur.
