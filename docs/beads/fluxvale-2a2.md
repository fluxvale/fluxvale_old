# beads Task: 2a2 — Create FluxCD/GitOps Code Review Skill

## Goal
Create a specialized code review skill for FluxCD GitOps configurations.

## Context
This is the eleventh and final tech-specific review skill (Option C).

## Decisions

- **Skill location**: `.agents/skills/review-fluxcd-gitops/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when FluxCD files change
- **Review scope**: Kustomizations, HelmReleases, GitRepositories, GitOps best practices
- **Fix suggestions included**: Yes, with code examples
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- FluxCD docs: https://fluxcd.io/docs/

## Validation

- Skill file created at `.agents/skills/review-fluxcd-gitops/SKILL.md`
- Contains specific review checklists for FluxCD/GitOps

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #65
- **Outcome:** Created `.agents/skills/review-fluxcd-gitops/SKILL.md` with comprehensive review checklist for FluxCD GitOps configurations
