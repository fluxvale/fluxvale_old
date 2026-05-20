# beads Task: 01m — Fix pr-approval skill gap

## Goal

Close the gap in the `pr-approval` skill that allowed the agent to infer approval and merge PRs without receiving explicit approval from the engineer.

## Context

PR #49 was merged without the engineer's explicit approval. The agent applied review feedback and then incorrectly inferred approval from context. The `pr-approval` skill assumed the workflow started with "Engineer approves a PR" but had no hard gate to verify the engineer's most recent message actually contained approval language.

## Decisions

- Add a **Step 0: Verify Explicit Approval (MANDATORY)** before any merge action. The agent must check the engineer's last message for explicit approval language ("I approve", "ship it", "merge it", etc.).
- Add **NEVER self-approve** clause to the `When to Use` section.
- Add **Edge case: Agent merged without explicit approval** with recovery instructions.

## References

- Incident: PR #49 merged without explicit approval
- File: `.agents/skills/pr-approval/SKILL.md`

## Completion

- **Status:** Closed
- **Closed at:** 2026-05-20
- **Merged via:** PR #50
- **Outcome:** Added three guardrails to the `pr-approval` skill to prevent agent self-approval.
