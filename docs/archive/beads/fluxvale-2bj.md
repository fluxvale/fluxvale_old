# fluxvale-2bj — Document ozu.4 Ash learnings in platform AGENTS.md

**Source:** session-retrospective on fluxvale-ozu.4 (PR #293)
**Priority:** P3 · **Fix-layer:** AGENTS.md (`apps/platform/AGENTS.md`) · doc-only

## Goal

Capture the three recurring Ash/Pod-platform knowledge gaps that bit the ozu.4 session, so the next agent working on AshOban triggers, pods schema changes, or the Pod state machine doesn't repeat them.

## Context

Distilled from the ozu.4 retro. All three are AGENTS.md-layer (knowledge the agent didn't have), all recurring, all in `apps/platform/AGENTS.md`. One coherent batch — single-file doc PR.

## Decisions

Three ozu.4 learnings, routed by shape (revised after engineer review — keep AGENTS.md lean by putting review-checkable items in the review skill, not AGENTS.md):

**In `apps/platform/AGENTS.md`** (knowledge that needs context from a sibling section):
1. **Adding a REAL new `pods` column** — added a subsection right after "The pods nullable drift recurs on EVERY ash.codegen run". Commit a snapshot recording the new column while reverting `cluster_id`/`port`/`image` back to `allow_nil?: false`. This is the direct sibling of that existing section, so it belongs adjacent — moving it to a skill would orphan it from its context. (Evidence: ozu.4 first deleted the whole regenerated snapshot; the Ash review flagged `deployed_at` needed one.)

**In `.agents/skills/review-ash-framework/SKILL.md`** (review-checkable gotchas — systematizes the catch that ozu.4's review made by luck, and keeps AGENTS.md lean):
2. **AshOban scheduled triggers bump `updated_at` every run** — added under `### Changes` as item 4. A scheduled trigger's action commits on every run even with no attribute changes, so `update_timestamp` fires each sweep; flag `updated_at` used as a staleness signal, recommend a dedicated timestamp. (Evidence: ozu.4 planned a stuck-deploy timeout on `updated_at`, discovered the pollution mid-implementation, rescoped to `deployed_at`.)
3. **State-machine teardown transitions when adding a state** — extended the existing `State Machine Validations` checklist item. Verify `<new> → :pending` / `<new> → :error` are in `@valid_transitions` and the new state is in `destroy`/`destroy_k8s` status guards; flag the missing regression test. (Evidence: ozu.4 added `:starting` to a destroy guard but missed `:starting → :pending`; the suite stayed green and only the review caught it.)

**Tradeoff acknowledged:** AGENTS.md (always-loaded) informs the plan and prevents rework; a review-skill check fires at review time (reliable, before merge, but after one rework cycle). The split puts each note where its shape fits best. A broader AGENTS.md-slimming effort (the existing Migration/JSON:API/Formatter gotcha sections are the real bulk) is out of scope — flagged as a possible future retro issue.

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
