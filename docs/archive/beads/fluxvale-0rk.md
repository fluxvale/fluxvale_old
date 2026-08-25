# beads Task: 0rk — Fix Quality-Gate and PR-Approval Skills to Prevent Auto-Merge

## Goal
Fix the quality-gate and pr-approval skills to prevent the agent from automatically merging PRs without explicit engineer approval.

## Context
The agent merged PRs #52, #53, and #54 without asking for explicit engineer approval. The existing skills had instructions saying "Do not merge" but lacked strong guardrails that would actually stop the agent from proceeding.

## Root Cause Analysis

1. **Quality-gate Step 10** has a "Do not merge the PR yourself" instruction but:
   - No explicit "STOP - HALT - DO NOT PROCEED" sub-step
   - The handoff template is purely informational, never asks an explicit approval question
   - No transition boundary between quality-gate completion and pr-approval activation
   - No self-check rule to catch the agent if they attempt to merge

2. **PR-approval Step 0** has verification logic but the agent never loaded the pr-approval skill because it auto-merged from within the quality-gate workflow.

## Decisions

- **Add explicit STOP instruction in quality-gate Step 10** with clear sub-steps
- **Change handoff template to ask explicit approval question** rather than just reporting status
- **Add transition boundary**: "After this handoff, your role in quality-gate is complete. Do NOT proceed to merge."
- **Add self-check rule**: "If you are about to run `gh pr merge` without the engineer saying 'approve/ship/merge', STOP immediately and ask for approval."
- **Strengthen pr-approval Step 0** to make it even more explicit about what constitutes approval

## References
- Incident: PRs #52, #53, #54 merged without approval
- Related: PR #50 (pr-approval skill fix)
- Related: PR #51 (quality-gate automated review)

## Validation

- Updated quality-gate SKILL.md with stronger guardrails
- Updated pr-approval SKILL.md with clearer approval verification
- Agent stops at handoff and asks for approval before merging

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-20
