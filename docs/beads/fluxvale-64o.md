# beads Epic: 64o — Dev Verification Automation

## Goal

Reduce engineer review burden by automating verification of dev output across three layers — API contract, UI/UX flows, and full-stack deployments — so that less manual review is needed to trust each PR.

## Context

FluxVale is pre-launch with rapidly evolving UX/UI/API. The engineer currently reviews AI-generated PRs by hand. This epic explores and implements automation that makes dev output verifiable without manual review: PR-attached artifacts (screenshots, video), API smoke/contract checks (Bruno, OpenAPI diff), and ephemeral preview environments (Storybook preview, full review apps).

The codebase already has the building blocks: Docker images built per PR (`platform-build.yml`, `web-build.yml`), GHCR publishing on `main`, FluxCD GitOps with `staging/` + `production/` + `image-automation/`, Traefik ingress + cert-manager, an auto-generated OpenAPI spec, Storybook (bz4.3), and ~80 web + ~30 platform tests. No existing beads issue covers review automation — this is greenfield.

The engineer flagged that early-days volatility makes some options impractical *yet*. Per the chosen structure, **the investigation spike (`64o.4`) gates all implementation sub-tasks** — nothing is built until the spike ranks options against current state and produces a now/defer recommendation.

## Decisions

### Structure
- **New dedicated epic** for automated dev verification. No existing coarse ticket is superseded (greenfield — `bd search` for review app / bruno / automation returned nothing).
- **8 sub-tasks** across 4 phases (confirmed with engineer 2026-06-22).
- **Investigation-first gating (engineer-approved):** the spike (`64o.4`) gates all implementation sub-tasks. Nothing is built until the spike ranks options against current state and early-days volatility, and recommends a now/defer split. This avoids investing in options (e.g. review apps) that may be impractical pre-launch.

### Phased priority
- **Phase 1 (`.5` Bruno, `.6` OpenAPI diff, `.8` screenshots)** = cheap, low-maintenance wins.
- **Phase 2 (`.1` video, `.2` review apps, `.7` Storybook preview)** = higher investment; likely partially deferred per spike recommendation.
- **Phase 3 (`.3` closeout)** = runbook + AGENTS.md.

### Preserved / out of scope
- No production monitoring/observability (covered by `fluxvale-5yx`).
- CI quality gates themselves are already mature — this epic adds *verification artifacts*, not more gates.
- Post-launch visual-regression tuning deferred within `.7` if needed.

### Note on child numbering
Child IDs (`.1`-`.8`) were assigned non-deterministically by `bd create` under concurrent execution and do **not** sort by phase. The Sub-task Breakdown table below is the authoritative mapping of ID → task → phase.

## Sub-task Breakdown

| Issue | Task | Phase | Status |
|-------|------|-------|--------|
| `fluxvale-64o.4` | Investigation spike: rank all options vs current state; produce now/defer recommendation doc | 0 — Enabler | open |
| `fluxvale-64o.5` | Bruno API smoke suite (OpenAPI import + `bru run` in CI vs staging) | 1 — Quick wins (gated by `.4`) | open |
| `fluxvale-64o.6` | OpenAPI diff PR comment (`oasdiff`) | 1 — Quick wins (gated by `.4`) | open |
| `fluxvale-64o.8` | Playwright E2E smoke + per-PR screenshot artifacts | 1 — Quick wins (gated by `.4`) | open |
| `fluxvale-64o.1` | Playwright video recordings of key UX flows as PR artifacts | 2 — Higher investment (gated by `.4`) | open |
| `fluxvale-64o.2` | Ephemeral review apps per PR (full stack + subdomain + teardown) | 2 — Higher investment (gated by `.4`) | open |
| `fluxvale-64o.7` | Per-PR Storybook preview deploy | 2 — Higher investment (gated by `.4`) | open |
| `fluxvale-64o.3` | Closeout: runbook + AGENTS.md verification section + deferred-why record | 3 — Closeout | open |

### Dependency graph

```
64o.4 (spike) ──┬──> 64o.5 (bruno)       ──┐
                ├──> 64o.6 (oas diff)       │
                ├──> 64o.8 (screenshots)    ├──> 64o.3 (closeout)
                ├──> 64o.1 (video)          │
                ├──> 64o.2 (review apps)    │
                └──> 64o.7 (storybook)      ┘
```

The spike gates ALL implementation sub-tasks (investigation-first model). Closeout depends on everything.

## References

- CI structure: `.github/workflows/{ci,platform-build,web-build,platform-publish,web-publish}.yml`
- FluxCD GitOps: `infra/flux/{staging,production,image-automation}/`
- K8s templates: `infra/kubernetes/templates/{deployment,ingress,pvc,secret,service}.yaml`
- OpenAPI generation: `apps/web` `npm run generate-types` (consumes platform OpenAPI)
- Storybook: `apps/web` (delivered by `fluxvale-bz4.3`)
- Related epics: `fluxvale-5yx` (monitoring — out of scope), `fluxvale-i2q` (networking/DNS — relevant to review-app subdomains in `64o.2`)

## Validation

- The `.4` spike delivers a recommendation doc ranking each option: do-now / defer-to-launch / reject.
- Each implementation sub-task ships its own validation criteria (per child doc).
- `.3` closeout updates AGENTS.md with a "Verification" section and records what was deferred + why.
- Epic complete when the implemented sub-tasks are merged and the deferred items have tracked follow-ups.

## Completion

- **Status:** Planning
- **Started at:** 2026-06-22
- **Sub-tasks:** 0/8 complete
