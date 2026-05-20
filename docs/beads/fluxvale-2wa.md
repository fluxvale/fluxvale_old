# beads Task: 2wa — Create Docker/Containerization Code Review Skill

## Goal
Create a specialized code review skill for Dockerfiles and containerization best practices.

## Context
This is the seventh of 11 tech-specific review skills (Option C).

## Decisions

- **Skill location**: `.agents/skills/review-docker/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when Docker files change
- **Review scope**: Dockerfiles, docker-compose, image security, build optimization
- **Fix suggestions included**: Yes, with code examples
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Docker docs: https://docs.docker.com/

## Validation

- Skill file created at `.agents/skills/review-docker/SKILL.md`
- Contains specific review checklists for Docker

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #61
- **Outcome:** Created `.agents/skills/review-docker/SKILL.md` with comprehensive review checklist for Docker and containerization
