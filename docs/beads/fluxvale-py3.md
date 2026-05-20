# beads Task: py3 — Create OpenTofu/Terraform Code Review Skill

## Goal
Create a specialized code review skill for OpenTofu/Terraform infrastructure code.

## Context
This is the sixth of 11 tech-specific review skills (Option C). It focuses on infrastructure-as-code patterns.

## Decisions

- **Skill location**: `.agents/skills/review-opentofu-terraform/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when .tf/.tfvars files change
- **Review scope**: Resources, modules, variables, state management, security, providers
- **Fix suggestions included**: Yes, with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Related: review-kubernetes-helm, review-ansible
- OpenTofu docs: https://opentofu.org/docs/

## Validation

- Skill file created at `.agents/skills/review-opentofu-terraform/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for OpenTofu/Terraform
- Includes fix suggestions with code examples

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #60
- **Outcome:** Created `.agents/skills/review-opentofu-terraform/SKILL.md` with comprehensive review checklist for OpenTofu/Terraform
