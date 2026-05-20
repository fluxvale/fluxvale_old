# beads Task: s70 — Create GitHub Actions Code Review Skill

## Goal
Create a specialized code review skill for GitHub Actions workflows.

## Context
This is the eighth of 11 tech-specific review skills (Option C).

## Decisions

- **Skill location**: `.agents/skills/review-github-actions/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when .github/workflows/ files change
- **Review scope**: Workflow structure, security, efficiency, caching, secrets
- **Fix suggestions included**: Yes, with code examples
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- GitHub Actions docs: https://docs.github.com/en/actions

## Validation

- Skill file created at `.agents/skills/review-github-actions/SKILL.md`
- Contains specific review checklists for GitHub Actions

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #62
- **Outcome:** Created `.agents/skills/review-github-actions/SKILL.md` with comprehensive review checklist for GitHub Actions workflows
