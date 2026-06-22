# beads Task: 64o.7 — Per-PR Storybook preview deploy

## Goal

Deploy a per-PR Storybook instance (via Chromatic or a static deploy) so component-level changes in `apps/web/src/components/ui/` are reviewable in isolation, without running the app or checking out the branch.

## Context

Phase-2 higher-investment item in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Storybook already exists (delivered by `fluxvale-bz4.3`), so the foundation is in place. The spike decides Chromatic (hosted, adds visual regression as a bonus but costs $) vs. a free static Storybook deploy per PR (e.g. GH Pages preview, Netlify deploy preview, or an ephemeral K8s deploy).

Particularly valuable for the design-system adoption epic (`fluxvale-ma6`) where component changes are frequent and isolation matters.

## Decisions

- **Hosting (spike-dependent):** Chromatic (turnkey, paid, adds visual regression) vs. static deploy per PR (free, DIY). Spike recommends.
- **Trigger:** PRs touching `apps/web/src/components/ui/**` or story files.
- **PR integration:** Comment with the Storybook URL for that PR.

## Scope Boundaries

- **In:** Per-PR Storybook deploy + PR comment.
- **Out:** Visual regression tuning (Chromatic's diff approval workflow) — follow-up if Chromatic is chosen and noise is high.

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation — Chromatic vs static)
- Storybook: `apps/web` (`fluxvale-bz4.3`), `.storybook/` config
- Design system: `fluxvale-bz4`, `fluxvale-ma6`
- Chromatic: https://www.chromatic.com

## Validation

- PRs touching components get a per-PR Storybook URL in a comment.
- Storybook builds and deploys successfully.

## Completion

- **Status:** Planning
- **Claimed at:** —
