# beads Task: 422 — pr-approval completion doc-commit re-triggers CI and delays merge

## Goal
Stop `pr-approval` from pushing a post-approval "task doc → Closed" commit, which re-triggers CI and blocks the immediate merge. Finalize the task doc's Completion block at quality-gate handoff instead, so `pr-approval` only closes beads + merges.

## Context
Filed by the ge3.2 session retrospective (PR #259). At PR #259's merge, the pr-approval flow pushed a completion-bookkeeping commit (task doc → "Closed, merged via PR #N") right before `gh pr merge`. Branch protection requires the "CI Complete" check; the new commit invalidated it → `gh pr merge` failed ("Required status check CI Complete is expected"), forcing a ~5-min second CI run purely to merge a one-line doc edit. This recurs on every merge.

## Decisions
- **Finalize the doc at handoff, not at merge.** The PR number is known at PR creation (quality-gate Step 8c), so the `## Completion` block is written there. `pr-approval` then needs no new commit.
- **`pr-approval` Step 5 becomes conditional** — only commit+push if the doc genuinely changed (fallback). Added a note explaining the CI re-trigger friction so the agent understands why to skip it. If a push does happen, wait for CI before merging.
- **`pr-approval` Step 4a** notes the doc was finalized at handoff and is usually a no-op.
- **`quality-gate` Step 8c** now says to *finalize* the Completion block (PR# + status) at handoff, explicitly so pr-approval needs no post-approval push.

## Validation
- Docs/skill-only change. CI green.
- Replay: with the doc finalized at handoff, `pr-approval` performs no Step 5 push → `gh pr merge` succeeds on the first attempt against the already-green check (no second CI cycle).

## References
- Originating session: PR #259 (fluxvale-ge3.2)
- Skills: `.agents/skills/pr-approval/SKILL.md` (Step 4a, Step 5); `.agents/skills/quality-gate/SKILL.md` (Step 8c)

## Completion
- **Status:** Closed
- **Closed at:** 2026-07-09
- **Merged via:** PR #264
- **Outcome:** pr-approval Step 5 is now conditional (no post-approval doc push); quality-gate Step 8c finalizes the task doc's Completion block at handoff so merges no longer pay a second CI cycle for bookkeeping.
