---
name: create-epic
description: Guides the end-to-end creation of an epic (tracking issue) with sub-task issues — epic plus children, dependency notes, task-list wiring, and supersession of any coarse tickets the epic replaces. Use before breaking a large body of work into per-page/per-flow sub-tasks.
when_to_use: Activate when the user asks to create an epic, decompose a coarse ticket into multiple children, or plan a multi-page/multi-flow body of work. Triggers include "create an epic for X", "break this into tickets", "I want an epic covering these pages".
---

# Create Epic

This skill standardizes how an epic and its sub-tasks are created on GitHub Issues. It exists so that epic creation is **consistent, complete, and reviewable** — no missing children, no forgotten supersession, no ad-hoc dependency notes.

An **epic** is a GitHub issue labeled `epic` whose body carries the breakdown (goal, scope, sub-task table, dependency notes) and a **task list** (`- [ ] #N`) that tracks completion automatically as children close.

## When to Use

Activate whenever:
- The user says "create an epic", "I want an epic for X", "break this into tickets"
- A single coarse issue needs to be decomposed into per-page/per-flow sub-tasks
- You're about to run multiple `gh issue create` calls that share a parent

**Do NOT use this for** a single standalone task — use `gh issue create` + the `task-planning` skill instead.

## Rule: Plan the Structure Before Creating Anything

Before any `gh issue create`, agree with the user on:
1. **Epic title and one-line goal**
2. **The sub-task list** (titles + one-sentence scope each)
3. **Granularity** (per-page? per-flow? per-component-type?)
4. **Dependencies** (which sub-tasks are enablers, which are parallel, which is closeout)
5. **Supersession** — does this epic replace an existing coarse issue?

Present this structure to the user and get confirmation. Only then create issues.

## Step 1: Create the Epic

```bash
gh issue create --repo fluxvale/fluxvale \
  --title "<Epic title>" --label epic,<priority> \
  --body-file /tmp/epic.md --json url --jq .url
```

Epic body structure:

```markdown
## Goal
...

## Context
...

## Scope
**In scope:** ...
**Out of scope:** ...

## Sub-task breakdown
| Issue | Task | Phase | Depends on |
| --- | --- | --- | --- |
| #TBD | ... | enabler | — |
| #TBD | ... | body | #enabler |
| #TBD | ... | closeout | all |

## Task list
- [ ] #TBD

## References
- ...
```

(The `#TBD` entries get real numbers after Step 2 — edit the epic body once children exist. GitHub task lists render live completion progress.)

## Step 2: Create Child Issues — **sequentially, in order**

Create children one at a time, in the order they appear in the breakdown, so issue numbers ascend in a stable, human-predictable order:

```bash
for i in 1 2 3; do
  gh issue create --repo fluxvale/fluxvale \
    --title "$(sed -n ${i}p /tmp/titles.txt)" \
    --label <priority> \
    --body-file /tmp/epic-child-${i}.md \
    --json url --jq .url
done
```

Each child body should include: **Goal**, **Context** (where it fits + dependencies), **Decisions/Scope**, **Validation**, **References** (parent epic + dependency issue numbers — e.g. "Depends on: #412", "Part of epic: #410").

> **Why sequential:** GitHub Issues has no child-numbering counter like beads did, but sequential creation keeps issue numbers aligned with the breakdown table order, which makes every later reference (comments, task lists, dependency notes) unambiguous.

After all children exist, **edit the epic body** to replace the `#TBD` placeholders with real numbers (`gh issue edit <epic> --body-file /tmp/epic-final.md`).

## Step 3: Record Dependencies

GitHub Issues has no native dependency graph. Encode dependencies in two places:

1. **Child body:** a `Depends on: #X` line in Context (the first thing an agent reads when claiming).
2. **Epic breakdown table:** a "Depends on" column.

Common patterns:
- **Enablers first**: foundational sub-tasks (primitives, token sweep) block the rest.
- **Parallel body**: per-page/per-flow sub-tasks depend only on enablers, not each other (distinct files → low merge contention).
- **Closeout last**: the verification/cleanup issue depends on everything.
- **Stretch gates**: optional sub-tasks gate on the body, not vice-versa.

## Step 4: Handle Supersession

If the epic replaces an existing coarse issue:

```bash
# Close the old issue with a pointer to the new epic
gh issue close <old-issue> --comment "Superseded by #<new-epic> — decomposed into <N> sub-tasks. See the epic's task list."
```

If the old issue has a plan thread worth preserving, link it in the epic body's References.

## Step 5: Add Everything to the Board

The board is the glance view — untracked issues are invisible to it:

```bash
gh project item-add 1 --owner fluxvale --url <issue-url>
```

Add the epic and every child, all landing in **Backlog**. (Children enter **In Progress** individually as they're claimed — the epic card stays in Backlog until work begins on it, then tracks overall completion via its task list.)

## Step 6: Commit Any Repo-Side Changes

Epic creation is normally pure GitHub (no repo commit). If the epic motivated a docs/skill change, that goes through the normal PR flow on a `pm/` branch — see the `branch-hygiene` and `quality-gate` skills.

## Verification Checklist

Before declaring the epic created:
- [ ] Epic issue exists, labeled `epic`, with breakdown table + task list of real issue numbers
- [ ] All N child issues exist with correct titles/priority labels
- [ ] Every child body names its dependencies and parent epic
- [ ] Epic task list renders all children (`- [ ] #N` per child)
- [ ] Superseded issue (if any) is closed with a pointer to the epic
- [ ] Epic + all children added to the board
- [ ] Plan comments posted per the `task-planning` skill happen **when each child is claimed**, not up front — the child issue body carries the breakdown-level context; the plan comment carries the implementation plan

## Anti-Patterns

- **Creating only the epic and deferring children.** A task list full of `#TBD` is a plan, not an epic. Create all children in the same session.
- **Parallel child creation.** `gh` handles concurrent creates fine, but out-of-order issue numbers scramble the breakdown table's implied ordering. Create sequentially.
- **Skipping the board.** Issues not on the project board don't exist in the glance view — always `gh project item-add`.
- **Forgetting supersession.** If the new epic replaces a coarse issue, leaving the old issue open creates stale tracking. Close it with a pointer.
- **Over-nesting.** GitHub has no sub-sub-issues. If a sub-task is too big, split the epic or refine granularity during planning.
- **Baking per-child implementation plans into the epic.** The epic carries breakdown-level context; implementation plans are plan comments on each child (posted at claim time via `task-planning`). Don't pre-write N detailed plans up front — they go stale.

## One-Line Usage

```
Create an epic for <body of work>
```
