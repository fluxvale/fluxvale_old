---
name: pr-approval
description: Handles the PR approval workflow when an engineer is satisfied with changes. Closes the beads task, updates metadata and docs, pushes the changes to the PR, merges it, cleans up the branch, and confirms completion.
when_to_use: Activate when the engineer says they approve a PR, consider the work done, or tells you to merge a PR they have reviewed.
---

# PR Approval Workflow

This skill handles the end-to-end approval and merge flow for a reviewed PR. It ensures beads state, task documentation, and the codebase stay in sync.

## When to Use

Activate this skill **only** when the engineer gives **explicit approval** to merge, using unambiguous phrases like:

- "I approve these changes"
- "This looks good, merge it"
- "Ship it"
- "Merge the PR"
- "I'm happy with this"

**Do NOT activate this skill** for vague or informal statements like "looks good", "let's get this merged", or "CI passed". When in doubt, ask for explicit approval before merging.

**NEVER self-approve.** Completing review feedback, fixing issues, or passing CI does **not** constitute approval. You must receive an explicit "approve/ship/merge" message from the engineer **after** all fixes are complete. If you are unsure whether the engineer approved, **ask for confirmation before merging.**

See `branch-hygiene` skill for the full merge approval policy.

## Quick Decision Tree

```
Engineer approves a PR
├── Verify explicit approval in engineer's LAST message
│   └── If the last message was review feedback, questions, or "address this" → STOP
│       └── Ask: "All feedback is addressed. Do you approve the merge?"
│
├── Identify PR and beads issue
│   └── From current branch, PR context, or ask if ambiguous
│
├── Pre-merge verification (MANDATORY)
│   ├── Beads task/epic status: must be closed
│   └── Task doc in docs/beads/: must have a "Completion" section marked done
│       └── If either is missing → do them NOW before merge
│
├── Close the beads task
│   └── bd close <issue-id> --reason "Merged via PR #N"
│
├── Update artifacts
│   └── Update docs/beads/<issue-id>.md with completion summary
│
├── Commit and push
│   └── git add -A && git commit && git push
│
├── Merge the PR
│   ├── Step 5 pushed a commit (CI re-triggered)? → gh pr merge --squash --auto + poll until MERGED
│   └── No commit pushed (CI still green)?        → gh pr merge --squash --delete-branch=false
│
└── Clean up
    ├── Switch to main
    ├── Pull latest
    └── Delete the feature branch
```

## Step 0: Verify Explicit Approval (MANDATORY)

Before doing anything else, confirm the engineer's **most recent message** contains explicit approval language. Review feedback, task assignments, questions, or instructions like "address this" are **not** approvals.

- **If the engineer's last message says "I approve", "ship it", "merge it", "I'm happy with this"** → proceed to Step 1.
- **If the engineer's last message was review feedback, questions, or task instructions** → **STOP**. Do not proceed. Ask: "All feedback has been addressed. Do you approve the merge?"
- **If you are unsure** → **STOP**. Ask: "Do you approve merging this PR?"

**Never infer approval from context.** Only the engineer can approve their own PR.

### Batch / Sequential Work (CRITICAL)

When the user asks to work through a list of tasks ("do all of these one by one", "let's continue to the next"):

- Each task is authorized to **START** (implement, test, create PR).
- **Each PR merge still requires its own explicit approval.** "Continue to the next" means implement the next task — do **NOT** merge the current PR without asking.
- Approval for PR #1 does **NOT** carry over to PR #2. After each merge, re-load this skill and re-verify explicit approval before the next merge.
- If you find yourself running `gh pr merge` without the engineer having explicitly approved _that specific PR_ in their _most recent message_, **STOP immediately** and ask.

### Self-Check: Did You Skip the Handoff?

If you find yourself about to merge a PR but have NOT completed the quality-gate Step 10 handoff (where you asked the engineer to review and approve):

1. **STOP** — do not merge
2. Go back to quality-gate Step 10 and send the handoff message
3. Wait for the engineer's explicit approval
4. Only then load this skill and proceed

**The pr-approval skill is the ONLY place where merging happens.** If you are merging from anywhere else (quality-gate, branch-hygiene, or ad-hoc), you are violating the workflow.

## Step 1: Identify the PR and Beads Issue

Determine which PR the engineer is approving. Use context in this priority order:

1. **Current branch** (if on a feature branch):
   - Branches starting with `<id>-` (e.g., `p85-restructure-server-provisioning-epic`) → beads ID is `fluxvale-p85`
   - Branches starting with `feat/`, `fix/`, `chore/`, `docs/`, `refactor/`, `test/`, `infra/` → check for embedded beads ID or ask
   - Branches starting with `pm/` (e.g., `pm/restructure-server-provisioning-epic`) → **PM-only branch, no beads ID**
2. **Recent PR activity**: if the conversation was about a specific PR, use that PR number.
3. **Ask the engineer** if ambiguous: "Which PR are you approving?"

For branches with a beads ID, retrieve the issue:

```bash
bd show <issue-id> --format json | jq -r '.[0].title, .[0].status'
```

For `pm/` branches, skip beads retrieval — there may be no associated issue.

## Step 2: Pre-Merge Verification (MANDATORY)

**Before merging the PR, you MUST verify that both the beads issue and its task document are marked as done.** Do not proceed to merge until both conditions are satisfied.

### 2a: Verify Beads Task/Epic Status

Check the status of the associated beads issue:

```bash
bd show <issue-id> --format json | jq -r '.[0].status'
```

- **If the status is `closed`** → proceed.
- **If the status is `in_progress` or `open` and this PR fully delivers the task** → close it now:
  ```bash
  bd close <issue-id> --reason "Merged via PR #N"
  ```
- **If this PR is a PARTIAL delivery of a multi-PR task** (e.g. PR 1 of 2) → **do NOT close the beads issue.** Keep it `in_progress`, update the task doc's `Completion` block to record this PR's merge (`Merged via PR #N`), and list the remaining PR(s). Closing it would misrepresent the task as complete. Proceed to merge.
- **If there is no beads issue** (PM-only branch) → skip this check.

### 2b: Verify Task Document is Marked Done

Check the task document in `docs/beads/`:

```bash
grep -i "completion\|status.*done\|status.*closed" docs/beads/<issue-id>.md
```

- **If the doc has a "Completion" section with "Closed" or "Done" status** → proceed.
- **If the doc is missing a completion section** → update it (see Step 4b).
- **If the doc does not exist** → create it with a completion section (see Step 4b and Edge Cases).
- **If there is no beads issue** (PM-only branch) → skip this check.

**Do NOT merge the PR until both 2a and 2b are green.**

## Step 3: Close the Beads Task (if applicable)

If this is a **PM-only branch** (`pm/...`) or there is no associated beads issue:

- **Skip this step.** PM-only work does not require a beads task to be closed.

If there **is** a beads issue:
Close the issue with a reference to the PR:

```bash
bd close <issue-id> --reason "Merged via PR #N"
```

If the issue is already closed, note this and proceed.

## Step 4: Update Artifacts

### 4a: Update the Beads Task Document (if applicable)

If this is a **PM-only branch** (`pm/...`) or there is no beads issue:

- **Skip this step.** No task doc to update.

If there **is** a beads issue, ensure the task document's `## Completion` block is finalized.

> **The doc should already be marked Closed at quality-gate handoff.** The `## Completion` block (`Status: Closed`, `Merged via: PR #N`, outcome) is written at quality-gate Step 8c / 11c as the final commit before the initial CI run — see root AGENTS.md "Record PR state durably". If it was, this step is a **no-op** and you skip Step 5's commit — which matters: a post-approval commit re-triggers CI and blocks the immediate merge (the fluxvale-422 friction). Only edit the doc here if its Completion block is genuinely missing or lacks the PR number.

If the doc still needs the completion summary, append it now:

```markdown
## Completion

- **Status:** Closed
- **Closed at:** YYYY-MM-DD
- **Merged via:** PR #N
- **Outcome:** Brief summary of what was delivered
```

Example:

```markdown
## Completion

- **Status:** Closed
- **Closed at:** 2026-05-17
- **Merged via:** PR #26
- **Outcome:** Restructured the Server Provisioning epic into 16 reviewable child issues and updated the quality-gate skill with a Beads Project Management Exemption.
```

## Step 5: Commit and Push (only if the doc changed)

**If Step 4 made no doc edit** (the Completion block was already finalized at handoff — the common case), **skip this step entirely** and go to Step 6. A commit pushed here re-triggers CI and invalidates the green "CI Complete" check, so `gh pr merge` then fails with *"Required status check CI Complete is expected"* and you wait a full CI cycle just to merge a doc edit. That's the fluxvale-422 friction — avoid it by finalizing the doc before approval.

Only commit and push if you actually changed the task doc:

```bash
git add -A
git commit -m "Mark <issue-id> as closed and update task doc"

PR #N — <issue-id> completion

- Update docs/beads/<issue-id>.md with completion summary
```

Push to the feature branch. This adds the commit to the open PR:

```bash
git push
```

If you did push a commit here, **wait for CI to go green again before Step 6** (`gh pr checks <N> --watch`), or the merge will be rejected.

## Step 6: Merge the PR

Merge behavior branches on **whether Step 5 pushed a commit** — i.e., whether CI was re-triggered after the green run the engineer approved. Default to **squash merge** unless the PR has multiple logically distinct commits worth preserving. **Always use `--delete-branch=false`** — branch deletion is handled explicitly in Step 7 to ensure proper cleanup order.

> **Workflow-file PRs need the `workflow` scope.** If the PR modifies `.github/workflows/**`, `gh pr merge` requires the token's `workflow` scope. The default agent token lacks it (`gh auth status` → `repo, gist, read:org, admin:public_key`, no `workflow`), and both `gh pr merge` (*"base branch policy prohibits"*) and `--auto` (*"... without workflow scope"*) fail — **don't poll `--auto`, it can't be enabled.** Either refresh the token (`gh auth refresh -h github.com -s workflow`) and retry, or hand off to the engineer for a UI merge (their browser session has full scope). See root AGENTS.md "GitHub Actions automation gotchas". (Concrete case: PR #329.)

### Path A: No commit pushed in Step 5 (the common case)

The Completion block was finalized at handoff, so Step 5 was a no-op and the "CI Complete" check is still green. Merge directly:

```bash
gh pr merge --squash --delete-branch=false
```

### Path B: A commit was pushed in Step 5 (CI re-triggered)

A fresh commit was just pushed, so the PR's status checks are re-running and a direct `gh pr merge` will return `BLOCKED` (`mergeStateStatus: BLOCKED`) until the new CI run passes. Do **not** wait-then-merge manually — that races "CI green" against the merge attempt. Instead **queue an auto-merge** and poll until it lands:

```bash
# Queue the merge — GitHub fires it the moment CI passes.
gh pr merge --squash --delete-branch=false --auto

# Poll until MERGED. Bounded: ~20 attempts × 30 s = 10 min ceiling.
N=<PR number>
for i in $(seq 1 20); do
  [ "$(gh pr view "$N" --json state --jq '.state')" = "MERGED" ] && break
  sleep 30
done
```

- If `--auto` is rejected (auto-merge disabled for the repo, or the PR isn't eligible), fall back to `gh pr checks "$N" --watch` then a direct `gh pr merge --squash --delete-branch=false`.
- If the poll loop exhausts 20 attempts without `MERGED`, **do not loop forever** — report the current state (`gh pr view "$N" --json state,mergeStateStatus`) and hand off to the engineer.

**Why `--auto` over wait-then-merge:** GitHub fires the merge the instant CI goes green, eliminating the race between "CI complete" and "merge attempt." The poll only confirms the merge landed; it does not gate it.

> **Alternative that avoids re-triggering entirely:** move the doc-update commit to a post-merge fast-follow on `main` instead of a Step 5 push. The preferred path stays Path A — finalize the Completion block at quality-gate handoff so Step 5 is a no-op. The fast-follow is a fallback when the doc genuinely couldn't be finalized earlier.

### Other merge failures

If `gh pr merge` fails because of unreviewed changes or genuine branch-protection rules (not the `BLOCKED`-from-CI case above), report the error and ask the engineer to merge manually or adjust settings.

## Step 7: Clean Up

After the PR is merged:

```bash
# Switch context to main. Two cases:
#
# 1. Working in the MAIN REPO (no worktree): just check out main.
git checkout main
#
# 2. Working in a WORKTREE: `git checkout main` FAILS because main is
#    already checked out by the primary working copy. Instead, `cd` to the
#    primary repo and run the rest of the cleanup from there:
#       cd ~/Work/FluxVale/fluxvale   # path to main repo, NOT the worktree
#    Then remove the worktree explicitly (see "If you started in a worktree"
#    below). See `worktree-workflow` Step 4 for the canonical pattern.

# Pull the merged changes
git pull origin main

# Verify main is up to date
git status  # should be clean

# Delete the local feature branch.
# Use -D (force) if the branch was squash-merged — squash doesn't preserve
# the original commits on the branch, so -d (safe) refuses.
git branch -D <branch-name>

# Delete the remote feature branch (if not already deleted by GitHub)
git push origin --delete <branch-name> 2>/dev/null || echo "Remote branch already deleted"
```

**If you started in a worktree** (the normal case per `worktree-workflow`), also remove the worktree directory explicitly — `git branch -D` does not clean up the working tree:

```bash
cd ~/Work/FluxVale/fluxvale              # back to the main repo
git worktree remove ../fluxvale-<id>     # removes the worktree directory
git worktree prune                       # cleans up stale worktree metadata
```

## Step 8: Confirm to the Engineer

Provide a concise completion summary. Adjust based on whether there was a beads issue:

**With beads issue:**

> ✅ **All done.**
>
> - **Beads issue** `<issue-id>` marked as closed
> - **Task doc** updated with completion summary
> - **PR #N** merged
> - **Branch** `<branch-name>` deleted
> - **Main** is up to date
>
> You're ready for the next task.

**PM-only (no beads issue):**

> ✅ **All done.**
>
> - **PR #N** merged
> - **Branch** `<branch-name>` deleted
> - **Main** is up to date
>
> You're ready for the next task.

**Offer a retro (if this was the session's final merge):** If this merge concluded the session (not a partial delivery of a multi-PR task), offer to run the `session-retrospective` skill to capture any friction while it's fresh — e.g. "Want a quick retro on this session before we move on?" This is an offer, not a gate; skip it if the engineer declines or the session continues into another task.

## Edge Cases

### PR Already Merged

If the engineer already merged the PR manually before saying "approve":

- Skip Step 6 (merge)
- Proceed directly to Step 7 (cleanup)
- The doc commit will need to be pushed to main directly (fast-follow PR) or committed on main if no branch protection prevents it

### Branch Protection Blocks Merge

If `gh pr merge` fails due to branch protection:

- Report the specific error
- Ask the engineer to merge manually or adjust protection rules
- After manual merge, proceed to Step 7

### No beads issue found

If the PR has no associated beads issue:

- Check if the branch is a `pm/` branch. If yes, proceed normally — PM-only work does not require a beads issue.
- If it's a code branch (`<id>-description`) without a matching beads ID, **do not proceed.**
- Remind the engineer: "Every unit of work must have a beads issue. Should I create one retroactively before closing this out?"

### Agent merged without explicit approval

If you discover that a previous agent (or you) merged a PR without the engineer's explicit approval:

- **Do NOT attempt to undo the merge** (revert, force-push, or reset) without the engineer's explicit permission.
- **Report it immediately.** Tell the engineer: "This PR was merged without your explicit approval. I should not have proceeded. The merge commit is `<oid>` on `main`. Do you want me to revert it?"
- **Wait for the engineer's direction.** They may accept the merge as-is, or they may ask you to open a revert PR.
- **Update this skill** if the root cause was a gap in the skill instructions.

### Beads doc missing

If `docs/beads/<issue-id>.md` does not exist:

- Create it with a minimal structure (Goal, Context, Decisions, Reference, Completion)
- Note in the commit that the doc was created retroactively

## One-Line Usage

For power users, the approval workflow can be triggered with:

```
Approve and merge this PR
```

Or:

```
This work is done — close it out
```
