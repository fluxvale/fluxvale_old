# beads Task: 64o.4 — Investigation spike: rank verification-automation options

## Goal

Produce a ranked recommendation document that decides, for each candidate verification-automation option, whether to implement now, defer to post-launch, or reject — gating all implementation sub-tasks in this epic.

## Context

This is the **enabler** sub-task for the Dev Verification Automation epic (`fluxvale-64o`). Per the engineer-approved investigation-first model, **nothing in the implementation sub-tasks proceeds until this spike completes.** The engineer flagged that early-days UX/UI/API volatility makes some options impractical *yet*; this spike makes that call concrete per-option.

Candidates to evaluate (from epic proposal):
- Bruno API smoke suite (`64o.5`)
- Playwright screenshots per PR (`64o.8`)
- OpenAPI diff PR comment (`64o.6`)
- Playwright video of UX flows (`64o.1`)
- Per-PR Storybook preview (`64o.7`)
- Ephemeral review apps per PR (`64o.2`)

For each: feasibility against current codebase/infra, cost to build, maintenance burden given rapid pre-launch change, and signal value to the reviewer.

## Decisions

- **Output:** A doc at `docs/beads/fluxvale-64o/fluxvale-64o.4-spike-findings.md` (findings live here; this task doc stays the plan) with a table: option | feasibility | build cost | maintenance burden (pre-launch) | reviewer signal | recommendation (now/defer/reject) | rationale.
- **Interview the codebase, not the internet:** Ground feasibility in what already exists (GHCR PR builds, FluxCD staging, OpenAPI gen, Traefik/cert-manager, Storybook) rather than generic tool claims.
- **Recommendation is binding for this epic:** "defer" items get their child task left open with a "defer to post-launch" note + a follow-up beads issue; "reject" items get their child closed with reason.

## Scope Boundaries

- **In:** Research, recommendation, updating child task statuses based on the now/defer/reject call.
- **Out:** Building any of the options (that's the other sub-tasks). Spike does not write CI/infra code.

## References

- Parent epic: `fluxvale-64o`
- Gates: `64o.5` (Bruno), `64o.6` (OpenAPI diff), `64o.8` (screenshots), `64o.1` (video), `64o.2` (review apps), `64o.7` (storybook)
- CI: `.github/workflows/{ci,platform-build,web-build,web-publish,platform-publish}.yml`
- FluxCD: `infra/flux/{staging,production,image-automation}/`
- K8s templates: `infra/kubernetes/templates/`
- OpenAPI: consumed by `apps/web` `npm run generate-types`
- Related: `fluxvale-i2q` (networking — review-app subdomains), `fluxvale-5yx` (monitoring — out of scope)

## Validation

- Findings doc exists with a row per candidate and a now/defer/reject recommendation each.
- Engineer signs off on the recommendation (explicit go-signal before implementation sub-tasks proceed).
- Child tasks updated: deferred items marked, rejected items closed with reason.

## Completion

- **Status:** Planning
- **Claimed at:** —
