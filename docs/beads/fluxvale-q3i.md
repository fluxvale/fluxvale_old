# beads Task: q3i — Fix agent workflow gaps

## Goal

Close the three workflow gaps exposed during fluxvale-435 by editing the existing agent skills and root AGENTS.md, so future tasks: (1) require explicit plan approval before coding, (2) proactively propose splitting large work into an epic, and (3) always use a worktree off main.

## Context

During fluxvale-435 the agent began coding after the engineer answered a single design question (not an approval), planned a multi-layer feature as one large PR, and used a plain branch in the main working copy (blocking parallel agent work). These trace to concrete doc gaps, not judgment alone:

- `task-planning/SKILL.md` Step 4 only requires "the user responds" — answering a design question satisfies it.
- No skill step assesses whether a task should be split; `create-epic` only fires on explicit cues.
- Root `AGENTS.md` "Starting Work" step 2 shows `git checkout -b`, directly contradicting `worktree-workflow/SKILL.md:9` ("Always do feature-branch work in a git worktree").
- `worktree-workflow` and `create-epic` have no entry in the AGENTS.md "Skill Mapping" table, so nothing tells the agent when to load them.

## Decisions

Single cohesive task (one PR) — the AGENTS.md and skill edits must be internally consistent, so splitting would risk contradiction between PRs.

Concrete edits:

1. **`task-planning/SKILL.md`**
   - **New Step 0 — Scope assessment**: before planning, judge whether the work spans multiple independent deliverables (e.g. data model vs integration vs UI vs seed). If so, propose splitting via the `create-epic` skill and STOP for confirmation. Soft heuristic: touches >1 app OR >3 distinct layers → propose split.
   - **New Step 1 — Worktree**: create a worktree off `origin/main` per `worktree-workflow` before writing the planning doc (so all task artifacts live in the worktree). Replaces any `git checkout -b`.
   - **Strengthen the approval gate (current Step 4)**: require an explicit go-signal ("begin", "start coding", "plan approved") that is DISTINCT from answering a Decisions question, and re-require it whenever the plan changes. Mirror `pr-approval`'s explicit-approval standard.

2. **`quality-gate/SKILL.md`** Step 0 (Branch Safety Check): replace the `git checkout -b` instruction with "the worktree was created at task start per `worktree-workflow`; if not on a worktree branch, create one now." Keep the branch-naming rules.

3. **Root `AGENTS.md`**
   - **"Starting Work"**: rewrite step 2 from `git checkout -b …` to `git worktree add …` (point to the `worktree-workflow` skill). Insert scope-assessment + explicit-approval language to match `task-planning`.
   - **"Skill Mapping" table**: add rows — starting any code task → `worktree-workflow` + `task-planning`; task looks multi-layer/multi-PR → `create-epic`; end-of-session merge → `pr-approval` (already used but make it explicit).

4. **`worktree-workflow/SKILL.md`** and **`create-epic/SKILL.md`**: no content change needed — they're correct; the gap is that nothing references them. (Verify only.)

## References

- Session that exposed the gaps: fluxvale-435 (PR #183)
- Skills: `.agents/skills/task-planning/`, `.agents/skills/quality-gate/`, `.agents/skills/worktree-workflow/`, `.agents/skills/create-epic/`
- Root `AGENTS.md`: "Starting Work" + "Skill Mapping" sections

## Validation

Docs/skills-only change → ran the **reduced** quality gate (decision tree: Steps 5 + 6 — beads sync + doc sync; no compile/test/coverage since no app code).
- Consistency check: `grep` for `git checkout -b` across `AGENTS.md`, `task-planning`, `quality-gate` → none remain (the workflow docs no longer contradict `worktree-workflow`).
- AGENTS.md "Starting Work" now matches `task-planning` Step 0/0b (worktree) and Step 4 (explicit approval).
- "Skill Mapping" table now has trigger rows for `worktree-workflow`, `create-epic`, `pr-approval`, `branch-hygiene`.

## Completion

- **Status:** In Progress (implementation complete; pending review)
- **Claimed at:** 2026-06-21
- **Closed at:** _(pending)_
- **Merged via:** _(pending)_
- **Outcome:** Strengthened `task-planning` (new Step 0 scope-assessment + worktree, strengthened Step 4 explicit-approval gate); rewired `quality-gate` Step 0/0c to worktrees; rewrote AGENTS.md "Starting Work" (worktree + scope + explicit approval) and extended the "Skill Mapping" table. `worktree-workflow` and `create-epic` left unchanged (correct; now wired in).
