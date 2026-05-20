# beads Task: 1do — Create Traefik/cert-manager Code Review Skill

## Goal
Create a specialized code review skill for Traefik ingress controller and cert-manager configurations.

## Context
This is the tenth of 11 tech-specific review skills (Option C).

## Decisions

- **Skill location**: `.agents/skills/review-traefik/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when Traefik/cert-manager files change
- **Review scope**: IngressRoutes, middlewares, TLS, entrypoints, certificates
- **Fix suggestions included**: Yes, with code examples
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Traefik docs: https://doc.traefik.io/traefik/
- cert-manager docs: https://cert-manager.io/docs/

## Validation

- Skill file created at `.agents/skills/review-traefik/SKILL.md`
- Contains specific review checklists for Traefik and cert-manager

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #64
- **Outcome:** Created `.agents/skills/review-traefik/SKILL.md` with comprehensive review checklist for Traefik and cert-manager
