# beads Task: a2f — Create Ansible Code Review Skill

## Goal
Create a specialized code review skill for Ansible playbooks, roles, tasks, and inventories.

## Context
This is the fourth of 11 tech-specific review skills (Option C). It focuses on Ansible infrastructure automation patterns.

## Decisions

- **Skill location**: `.agents/skills/review-ansible/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when infra/ansible/ files change
- **Review scope**: Playbooks, roles, tasks, handlers, templates, inventory, security, idempotency
- **Fix suggestions included**: Yes, with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Related: review-kubernetes, review-traefik, review-fluxcd
- Ansible docs: https://docs.ansible.com/

## Validation

- Skill file created at `.agents/skills/review-ansible/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for Ansible
- Includes fix suggestions with code examples

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #58
- **Outcome:** Created `.agents/skills/review-ansible/SKILL.md` with comprehensive review checklist for Ansible playbooks and roles
