# beads Task: r16 — Mark beads task doc Closed at handoff (not 'awaiting review')

## Goal
Refine the fluxvale-422 fix so the beads task doc is marked **Closed** (merged via PR #N) at quality-gate handoff — not left at "awaiting review".

## Context
#422 (PR #264) moved task-doc finalization from merge-time to handoff to avoid the post-approval CI cycle, but worded the handoff status as "awaiting review" and then skipped the merge-time push. Result: the merged doc lands at "awaiting review", not "Closed". Engineer intent (clarified in session): mark the doc Closed at handoff (the PR# is known; merge is expected) as the final pre-approval commit that rides the initial CI run.

## Decisions
- `quality-gate` Step 8c: "finalize and mark Closed" — write `Status: Closed`, `Merged via: PR #N`, outcome, as the final commit before the initial CI run. Notes the presumptuousness is intentional and trivially corrected if the PR is rejected.
- `pr-approval` Step 4a: doc is "already marked Closed at handoff" → no-op, skip Step 5's push.

## Validation
Docs/skill-only. Dogfooded: this task's own doc is marked Closed at handoff (PR# recorded pre-merge).

## References
- Refines: fluxvale-422 (PR #264)
- Skills: `.agents/skills/quality-gate/SKILL.md` Step 8c; `.agents/skills/pr-approval/SKILL.md` Step 4a

## Completion
- **Status:** Closed
- **Merged via:** PR #267
- **Outcome:** `quality-gate` Step 8c and `pr-approval` Step 4a now mark the task doc Closed (merged via PR #N) at handoff — the final pre-approval commit riding the initial CI run — so the merged doc is Closed and pr-approval needs no post-approval push.
