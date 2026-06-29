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

### Spike outcome (engineer-approved 2026-06-22)
- **Spike doc:** `docs/beads/fluxvale-64o/fluxvale-64o.4-spike-findings.md`
- **4 "now" (Phase 1 quick wins):** `64o.6` (OpenAPI diff), `64o.8` (Playwright screenshots w/ MSW), `64o.7` (Storybook artifact v1), `64o.5` (Bruno smoke).
- **2 deferred (post-launch):** `64o.1` (Playwright video — flow specs break on every UX change pre-launch), `64o.2` (review apps — prerequisite gaps: no PR image push, no wildcard cert, Postgres-per-PR; staging already auto-deploys from main).
- **Codebase findings that drove the split:** PR builds don't push images (`push: false`); staging auto-deploys continuously from `main` via FluxCD image-automation; platform needs Postgres per env; OpenAPI spec is dynamic (`/api/json/open_api`); full-page screenshots don't need selectors (low maintenance despite UX churn).
- **Closeout (`64o.3`) deps updated** to gate on the 4 "now" items only.
- **Addendum (2026-06-29):** `64o.9` (CI compose stack) added as a Phase-1 enabler. A feasibility re-check found that building images in the CI runner sidesteps all three reasons `64o.2` was deferred (no registry push needed, localhost needs no DNS/cert, Postgres dies with the job). `.5` (Bruno) and `.8` (Playwright) now depend on `.9` and repoint their targets from staging/MSW to the compose stack so they exercise the PR's actual changes. `64o.2` remains deferred for the subdomain + persistence case. See the spike findings addendum.

### Preserved / out of scope
- No production monitoring/observability (covered by `fluxvale-5yx`).
- CI quality gates themselves are already mature — this epic adds *verification artifacts*, not more gates.
- Post-launch visual-regression tuning deferred within `.7` if needed.

### Note on child numbering
Child IDs (`.1`-`.8`) were assigned non-deterministically by `bd create` under concurrent execution and do **not** sort by phase. The Sub-task Breakdown table below is the authoritative mapping of ID → task → phase.

## Sub-task Breakdown

| Issue | Task | Phase | Status |
|-------|------|-------|--------|
| `fluxvale-64o.4` | Investigation spike: rank all options vs current state; produce now/defer recommendation doc | 0 — Enabler | **closed** ✓ |
| `fluxvale-64o.9` | CI compose stack for per-PR full-stack verification (enabler consumed by `.5`/`.8`) | 1 — Enabler | open |
| `fluxvale-64o.6` | OpenAPI diff PR comment (`oasdiff`) | 1 — Quick wins | open |
| `fluxvale-64o.8` | Playwright E2E smoke + per-PR screenshot artifacts | 1 — Quick wins | open |
| `fluxvale-64o.7` | Per-PR Storybook preview deploy | 1 — Quick wins | open |
| `fluxvale-64o.5` | Bruno API smoke suite (OpenAPI import + `bru run` in CI vs compose stack) | 1 — Quick wins | open |
| `fluxvale-64o.1` | Playwright video recordings of key UX flows as PR artifacts | 2 — Higher investment | **deferred** ❄ (post-launch) |
| `fluxvale-64o.2` | Ephemeral review apps per PR (full stack + subdomain + teardown) | 2 — Higher investment | **deferred** ❄ (post-launch) |
| `fluxvale-64o.3` | Closeout: runbook + AGENTS.md verification section + deferred-why record | 3 — Closeout | open |

### Dependency graph

```
64o.4 (spike) ✓ ──┬──> 64o.9 (compose stack) ──┬──> 64o.5 (bruno)        ──┐
                  ├──> 64o.6 (oas diff)        └──> 64o.8 (screenshots)    ├──> 64o.3 (closeout)
                  └──> 64o.7 (storybook)                                    ┘

Deferred (not gating closeout):
  ❄ 64o.1 (video)       — revisit post-launch / when UX flows stabilize
  ❄ 64o.2 (review apps) — revisit post-launch / when fluxvale-i2q delivers wildcard subdomains
```

The spike (`64o.4`, now closed) gated all implementation sub-tasks. Per its findings (engineer-approved 2026-06-22), 4 items are "now", 2 are deferred. `64o.9` (added 2026-06-29) is a Phase-1 enabler that emerged from a feasibility re-check: it gives Bruno (`.5`) and Playwright (`.8`) a real per-PR full-stack target by building images in the CI runner — sidestepping the defer reasons for `64o.2` (no registry push, no DNS/cert, ephemeral Postgres). See the spike findings addendum (`fluxvale-64o.4-spike-findings.md`). Closeout gates on the "now" items (`.6`, `.7`, `.9`, and `.5`/`.8` which depend on `.9`).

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

- **Status:** In Progress (spike done; compose-stack enabler `.9` + 4 "now" items open)
- **Started at:** 2026-06-22
- **Sub-tasks:** 1/9 closed (spike), 2/9 deferred, 6/9 open
