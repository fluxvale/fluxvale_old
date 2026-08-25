# beads Task: ebk — clarify infra/flux has no kustomize overlay layer

## Goal
Add a short note to AGENTS.md that `infra/flux/base/` manifests are final (no overlay layer), so future agents don't assume staging/production overlays can inject fields like middlewares.

## Context
On PR #282 the gateway IngressRoute comment assumed "overlays will add middlewares" — but `infra/flux/staging/` and `production/` are standalone namespace-scoped resources, not kustomize patches over `base/`. The fresh code review caught the resulting plaintext-route risk. The Traefik HelmRelease has no global web→websecure redirect either, so a base IngressRoute that omits middlewares ships plaintext.

## Decisions
- One bullet appended to the existing "FluxCD HelmRelease Conventions" list in AGENTS.md (keeps it slim; the theme matches).
- Planning waived: user directed immediate work on the retro follow-ups.

## Validation
- AGENTS.md renders cleanly; the bullet states base/ is final and middlewares/config must be inline.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-16
- **Closed at:** 2026-07-16
- **Merged via:** PR #292
- **Outcome:** Added a bullet to AGENTS.md's FluxCD conventions clarifying infra/flux/base/ is final (staging/production are standalone, not overlays), so middlewares/env-spanning config go inline in base/.
