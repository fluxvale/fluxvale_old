# beads Task: 5t6 — Create Kubernetes/Helm Code Review Skill

## Goal
Create a specialized code review skill for Kubernetes manifests and Helm values.

## Context
This is the fifth of 11 tech-specific review skills (Option C). It focuses on Kubernetes and Helm infrastructure patterns.

## Decisions

- **Skill location**: `.agents/skills/review-kubernetes-helm/SKILL.md`
- **Callable from quality-gate**: Invoked from Step 9 when infra/kubernetes/ or infra/helm/ files change
- **Review scope**: K8s manifests, Helm values, CRDs, security contexts, resource limits, RBAC, namespaces
- **Fix suggestions included**: Yes, with code examples
- **Read-only review agent**: Uses `explore` subagent (Haiku) for cost efficiency
- **One-shot with max one fix round**: Follows quality-gate Step 9 pattern

## References
- Parent: Option C from fluxvale-e4b
- Related: review-ansible, review-traefik, review-fluxcd
- K8s docs: https://kubernetes.io/docs/
- Helm docs: https://helm.sh/docs/

## Validation

- Skill file created at `.agents/skills/review-kubernetes-helm/SKILL.md`
- Skill is loadable and callable from quality-gate
- Contains specific review checklists for Kubernetes and Helm
- Includes fix suggestions with code examples

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #59
- **Outcome:** Created `.agents/skills/review-kubernetes-helm/SKILL.md` with comprehensive review checklist for Kubernetes and Helm
