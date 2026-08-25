# beads Task: 4jf — Add task-planning agent skill

## Goal
Create a new agent skill (`task-planning`) that enforces a "plan before you code" workflow, and update `AGENTS.md` to include it in the Available Skills table.

## Context
Currently, agents can start coding immediately after claiming a beads issue. This sometimes leads to:
- Wasted time when the user's mental model differs from the agent's
- Missing documentation of decisions made during implementation
- Scope creep that could have been caught early

The `quality-gate` skill already enforces that a beads task doc must exist *before committing*, but there's no skill that enforces planning *before coding starts*.

## Decisions

- **New skill, not an extension of quality-gate**: The planning phase is conceptually distinct from the commit/push gate. Separating them keeps each skill focused.
- **Plan before code rule**: The skill instructs agents to create a `docs/beads/` document and get user approval before writing implementation code.
- **Waivable**: Users can explicitly say "skip planning, just do it" — the skill captures this decision retroactively rather than blocking.
- **Living document**: The planning doc is updated during implementation, not written once and forgotten.
- **AGENTS.md update**: Add the skill to the Available Skills table with a concise description.

## References
- Related skill: `fluxvale-quality-gate` (enforces docs exist before commit)
- Skill location: `.agents/skills/task-planning/SKILL.md`
- AGENTS.md: root `AGENTS.md` — Agent Skills section

## Validation
- Skill file exists at `.agents/skills/task-planning/SKILL.md`
- AGENTS.md contains the skill in the Available Skills table
- `make setup-agent-skills` will pick it up (it symlinks the whole `.agents/skills/` directory)

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-18
- **Closed at:** 2026-05-18
- **Merged via:** PR #38
- **Outcome:** Created `.agents/skills/task-planning/SKILL.md` with full planning workflow. Updated `AGENTS.md` to include the skill in the Available Skills table. Also relocated all m71 task docs into `docs/beads/fluxvale-m71/` epic subdirectory and updated the skill with explicit epic directory guidance.
