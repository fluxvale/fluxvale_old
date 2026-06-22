---
name: create-epic
description: Guides the end-to-end creation of a beads epic with sub-tasks — epic plus children, dependency wiring, all N+1 planning docs, and supersession of any coarse tickets the epic replaces. Use before breaking a large body of work into per-page/per-flow sub-tasks.
when_to_use: Activate when the user asks to create an epic, decompose a coarse ticket into multiple children, or plan a multi-page/multi-flow body of work. Triggers include "create an epic for X", "break this into tickets", "I want an epic covering these pages".
---

# Create Epic

This skill standardizes how a beads epic and its sub-tasks are created. It exists so that epic creation is **consistent, complete, and reviewable** — no missing child docs, no forgotten supersession, no ad-hoc dependency wiring.

## When to Use

Activate whenever:
- The user says "create an epic", "I want an epic for X", or "break this into tickets"
- A single coarse ticket (e.g. "migrate all the pages") needs to be decomposed into per-page/per-flow sub-tasks
- You're about to run multiple `bd create` calls that share a parent

**Do NOT use this for** a single standalone task — use `bd create` + the `task-planning` skill instead.

## Rule: Plan the Structure Before Creating Anything

Before any `bd create`, agree with the user on:
1. **Epic title and one-line goal**
2. **The sub-task list** (titles + one-sentence scope each)
3. **Granularity** (per-page? per-flow? per-component-type?)
4. **Dependencies** (which sub-tasks are enablers, which are parallel, which is closeout)
5. **Supersession** — does this epic replace an existing coarse ticket?

Present this structure to the user and get confirmation (use the `question` tool for the forks). Only then create issues.

## Step 1: Create the Epic

```bash
bd create --type epic --priority P1 --title "<Epic title>" --stdin --silent <<'EOF'
## Goal
...

## Context
...

## Scope
**In scope:** ...
**Out of scope:** ...

## Sub-task Breakdown
| Issue | Task | Phase |
...

## References
- ...
EOF
```

Capture the returned ID (e.g. `fluxvale-ma6`). `--silent` prints only the ID for easy capture.

## Step 2: Create Child Tickets

Create each child with `--parent <epic-id>`. Children auto-get the dotted ID (e.g. `fluxvale-ma6.1`). Write each description to a temp file first, then use `--body-file`:

```bash
bd create --type task --priority P1 --parent fluxvale-ma6 \
  --title "..." --body-file /tmp/epic-child-N.md --silent
```

Each child description should include: Goal, Context (where it fits + dependencies), Decisions/Scope, Validation, References (parent epic + dep IDs).

**⚠️ Create children sequentially, NOT in parallel.** `bd create --parent` assigns child numbers (`.1`, `.2`, `.3`, …) by insertion order. Parallel `bd create` calls race on this counter and scramble the numbering non-deterministically — `.1` won't be your first child, `.2` won't be your second, etc. This makes dependency wiring (Step 3) and doc naming (`fluxvale-64o.1.md`) a guessing game. Run them one at a time, or use a single sequential loop:

```bash
for i in 1 2 3; do
  bd create --type task --priority P1 --parent fluxvale-ma6 \
    --title "$(sed -n ${i}p /tmp/titles.txt)" \
    --body-file /tmp/epic-child-${i}.md --silent
done
```

## Step 3: Wire Dependencies

Use `bd dep add <child> <depends-on>`. Common patterns:

- **Enablers first**: foundational sub-tasks (e.g. primitives, token sweep) block the rest.
- **Parallel body**: per-page/per-flow sub-tasks depend only on enablers, not each other (distinct files → low merge contention).
- **Closeout last**: the verification/cleanup ticket depends on everything.
- **Stretch gates**: optional/stretch sub-tasks gate on the body, not vice-versa.

```bash
bd dep add fluxvale-ma6.3 fluxvale-ma6.1 --no-cycle-check   # page depends on enabler
# closeout depends on EVERY body task — wire one edge per body task:
for child in fluxvale-ma6.{1..9}; do
  bd dep add fluxvale-ma6.10 "$child" --no-cycle-check
done
```

Use `--no-cycle-check` for bulk wiring, then verify: `bd dep cycles` must report no cycles (exit 0).

## Step 4: Handle Supersession

If the epic replaces an existing coarse ticket:

```bash
# Link the supersession
bd dep add <new-epic> <old-ticket> --type supersedes

# Close the old ticket with a clear reason pointing at the new epic
bd close <old-ticket> --reason="Superseded by epic <new-epic>. Decomposed into <N> sub-tasks (<new-epic>.1 through <new-epic>.<N>)."
```

## Step 5: Create All N+1 Planning Docs (MANDATORY)

This is the step most often missed. An epic with N children gets **N+1 docs**:

| Doc | Path | Contents |
|-----|------|----------|
| Epic doc | `docs/beads/fluxvale-<epic>.md` | Goal, Context, Decisions, Sub-task Breakdown table, Dependency graph, References, Validation |
| Child doc (×N) | `docs/beads/fluxvale-<epic>/fluxvale-<epic>.<N>.md` | Goal, Context, Decisions, Scope Boundaries, References, Validation, Completion |

**Create the directory first**, then all docs:

```bash
mkdir -p docs/beads/fluxvale-<epic>
```

Each child doc mirrors the `task-planning` skill's required sections (Goal / Context / Decisions / References / Validation / Completion). The beads description and the doc may overlap — that's fine; the doc is the durable, reviewable artifact.

**Also update the superseded ticket's doc** (if any) to note the supersession in its status table.

## Step 6: Sync and Commit

```bash
bd dolt push                    # sync epic + children + supersession to the Dolt remote
git add docs/beads/             # all N+1 docs + any updated superseded-ticket doc
git commit -m "Plan <epic-id> epic and supersede <old-ticket>"
```

This is typically PM-only work (docs + beads state, no app code) → use a `pm/` branch. See the `branch-hygiene` and `quality-gate` skills.

## Verification Checklist

Before declaring the epic created:
- [ ] Epic issue exists in beads (`bd children <epic-id>` lists N children)
- [ ] All N child issues exist with correct titles/priorities
- [ ] `bd dep cycles` reports no cycles
- [ ] Superseded ticket (if any) is closed with a pointer to the new epic
- [ ] **N+1 docs exist** on disk (1 epic + N children) — `ls docs/beads/fluxvale-<epic>/`
- [ ] Superseded ticket's doc notes the supersession
- [ ] `bd dolt push` succeeded
- [ ] Docs committed and pushed

## Anti-Patterns

- **Parallel child creation.** Running multiple `bd create --parent` calls concurrently races on the child-number counter and scrambles `.1`/`.2`/`.3` ordering non-deterministically. This caused a major rework cycle on `fluxvale-64o` (13 wrongly-wired dependency edges, rewritten epic docs). Always create children sequentially.
- **Creating only the epic doc.** The per-child docs are required — they're where decisions and validation live per sub-task. (This was the gap that motivated this skill.)
- **Hand-editing the epic doc location.** Epic doc lives at `docs/beads/fluxvale-<epic>.md` (root); child docs inside `docs/beads/fluxvale-<epic>/`. This matches the `bz4` and `m71` convention — keep it consistent.
- **Forgetting `bd dolt push`.** Beads state lives in a local Dolt DB; without a push, other engineers/agents won't see the new epic.
- **Skipping supersession.** If the new epic replaces a coarse ticket, leaving the old ticket open creates stale tracking. Close it with a pointer.
- **Over-nesting.** Don't create sub-sub-tasks (e.g. `ma6.7.1`). If a sub-task is too big, split the epic or refine granularity during planning.

## Reference Example

`fluxvale-ma6` (Design System Adoption) — decomposed the coarse `fluxvale-bz4.7` "migrate pages to design tokens" into 10 per-page/per-flow sub-tasks. Epic doc at `docs/beads/fluxvale-ma6.md`; child docs at `docs/beads/fluxvale-ma6/fluxvale-ma6.{1..10}.md`. `bz4.7` closed as superseded.

## One-Line Usage

```
Create an epic for <body of work>
```
