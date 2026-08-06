# beads Task: 2na — pr-approval: handle BLOCKED merge from doc-commit CI retrigger

## Goal

Update the `pr-approval` skill's Step 6 so that when a doc-commit push retriggers PR CI, the merge is handled deterministically via `gh pr merge --auto` + a bounded poll loop, instead of hitting `BLOCKED` and improvising.

## Context

On PR #246 (ge3.1) and PR #251 (ge3.3), the pr-approval workflow pushed a "mark closed / update task doc" commit in Step 5, which retriggered the PR's CI. Step 6's `gh pr merge --squash` then returned `mergeStateStatus: BLOCKED` because the new commit's CI hadn't finished. The agent had to improvise with `gh pr merge --squash --auto --delete-branch=false` + an ad-hoc polling loop (~2–5 min) until the auto-merge fired.

A partial fix already landed (Step 5 now says "skip the commit if the doc was finalized at handoff" — the fluxvale-422 friction). But Step 6 still has no defensive handling for the case where a commit **was** pushed. The skill doesn't mention `BLOCKED`, `--auto`, or the poll strategy, so the agent improvises every time.

This is a **skill-layer fix** — `.agents/skills/pr-approval/SKILL.md` only.

## Decisions

- **Two-path Step 6**: Branch on whether Step 5 pushed a commit.
  - **No commit pushed** (the common case, doc finalized at handoff) → direct merge `gh pr merge --squash --delete-branch=false` (unchanged).
  - **Commit pushed** (CI retriggered) → `gh pr merge --squash --delete-branch=false --auto` to queue the merge, then poll `gh pr view <N> --json state` in a bounded loop until `MERGED`.
- **`--auto` over manual wait-then-merge**: `--auto` lets GitHub fire the merge the moment CI passes, with no risk of a race between "CI green" and "merge attempt." The poll loop just confirms it landed.
- **Bounded poll**: ~20 attempts × 30 s = 10 min ceiling. If the loop exhausts without `MERGED`, report and hand off to the engineer (don't loop forever).
- **`--delete-branch=false` retained**: cleanup is explicit in Step 7.
- **Note the alternative**: Document that moving the doc-commit to a post-merge fast-follow (on `main`) avoids retriggering PR CI entirely — but the preferred path remains "finalize the doc at quality-gate handoff" so Step 5 is a no-op.
- **Scope**: Single file (`.agents/skills/pr-approval/SKILL.md`). No code, no automated test — validation is the next real pr-approval merge behaving deterministically.

## References

- Beads issue: `fluxvale-2na`
- Skill file: `.agents/skills/pr-approval/SKILL.md` (Step 6, lines 217–231; Quick Decision Tree lines 48–59)
- Evidence PRs: #246 (ge3.1), #251 (ge3.3)
- Related friction: fluxvale-422 (doc finalized at handoff → Step 5 no-op)
- `gh pr merge --auto` docs: https://cli.github.com/manual/gh_pr_merge

## Validation

- **No automated test** (skill is prose/instructions). Verify by:
  1. Diff review: Step 6 clearly branches on "did Step 5 push?" and gives exact `--auto` + poll commands.
  2. Next pr-approval merge where a doc-commit is pushed: the agent queues `--auto` and polls once, instead of hitting `BLOCKED`.
- **Quality gate**: skill-only change → lint/build/typecheck are no-ops; CI green is the gate.

## Completion

- **Status:** Closed
- **Closed at:** 2026-08-06
- **Merged via:** PR #N (recorded at PR creation)
- **Outcome:** Rewrote `pr-approval` Step 6 into a two-path merge — Path A: direct `gh pr merge --squash --delete-branch=false` when Step 5 pushed no commit (CI still green); Path B: `gh pr merge --squash --delete-branch=false --auto` + a bounded poll loop (~20×30 s) when a Step 5 doc-commit re-triggered CI, replacing the `BLOCKED` improvisation seen on PRs #246/#251. Quick Decision Tree updated to match. Also documents the post-merge fast-follow alternative.
