# Spike Findings: 64o.4 — Dev Verification Automation options

> Status: **Draft for engineer sign-off.** Once approved, this drives which sub-tasks proceed now vs. defer.

## Executive summary

| Sub-task | Option | Recommendation | Rationale (short) |
|---|---|---|---|
| `64o.6` | OpenAPI diff PR comment | **NOW** | Near-zero maintenance; high signal for API changes; one-time CI wiring |
| `64o.8` | Playwright screenshots per PR | **NOW** (with MSW) | Directly addresses the review burden; full-page screenshots are low-maintenance |
| `64o.7` | Per-PR Storybook preview | **NOW** (artifact v1) | Self-contained, no backend dep; high value during `ma6` design-system adoption |
| `64o.5` | Bruno API smoke suite | **NOW** | Staging auto-deploys from main; OpenAPI endpoint exists; small smoke surface |
| `64o.1` | Playwright video of UX flows | **DEFER** | Flow specs break on every UX change pre-launch; screenshots cover static review now |
| `64o.2` | Ephemeral review apps per PR | **DEFER** | Prerequisite gaps (no PR image push, no wildcard cert, Postgres-per-PR) + highest maintenance |

**Net: 4 of 6 options are "now"; the 2 the engineer flagged as risky (video, review apps) defer.** Staging's continuous auto-deploy + the 4 "now" options cover the review-burden goal without the heavy infra.

---

## Codebase findings (what drove the recommendations)

### 1. PR builds do NOT push images
`web-build.yml:55` and `platform-build.yml:53` both set `push: false`. Only `*-publish.yml` push, and only on `push` to `main`. **Consequence:** review apps (`64o.2`) have a prerequisite gap — per-PR SHA-tagged images don't exist in the registry. Image-automation (`infra/flux/image-automation/`) tracks only `latest`.

### 2. Staging auto-deploys continuously from `main`
FluxCD `ImageUpdateAutomation` (`infra/flux/image-automation/image-update-automation.yaml`) scans `latest` every 5m, commits the new digest to `main`, and the staging overlay (`infra/flux/staging/`) reconciles. **`staging.fluxvale.com` is always running the latest `main`.** This is already a live target for Bruno smoke runs and any "deploy on merge" verification.

### 3. Platform requires Postgres per environment
`infra/flux/base/apps/platform-deployment.yaml` runs `migrate` + `seed` init containers using `fluxvale-platform-secrets` (DATABASE_URL et al.). **Review apps need a Postgres instance per PR** — real cost + complexity (lifecycle, secrets, cost of N concurrent DBs).

### 4. OpenAPI spec is dynamic (no static file)
Served at `/api/json/open_api` via `open_api_spex` 3.22.2 + `AshJsonApi.Router` (`apps/platform/lib/flux_vale_web/ash_json_api_router.ex`). No committed spec file; `generate-types` hits the live endpoint. **OpenAPI diff (`64o.6`) must generate the spec at two SHAs in CI** — either via `mix openapi.spec.json` (needs config wiring) or boot-and-curl. Feasible; one-time setup.

### 5. `vite preview` exists; pages need API for data
`apps/web/package.json:9` has `"preview": "vite preview"`. Self-contained for Home/Login (no data), but Dashboard/Pods need the platform API. **Screenshots (`64o.8`) should pair with MSW** to render fixture data without a backend — one-time mock setup that also serves video (`64o.1`) later.

### 6. Storybook is self-contained
Storybook 10.4.6 with `build-storybook`; no backend dependency. Components already have co-located `.stories.tsx`. **Storybook preview (`64o.7`) is the cheapest "now" option** — build + deploy static.

---

## Per-option assessment

### `64o.6` — OpenAPI diff PR comment → **NOW**
- **Feasibility:** Med-High. Generate spec at base+head SHA in CI (`mix openapi.spec.json` or boot+curl), run `oasdiff`, post sticky PR comment.
- **Build cost:** Med (one-time CI wiring; validate whether spec gen needs a DB — if so, Postgres service container in the job).
- **Maintenance:** **Very low** — pure automation; no per-PR upkeep.
- **Signal:** **High** — API contract impact at a glance; directly reduces review burden for platform PRs.
- **Risk:** Spec generation in CI may need app boot (DB). Mitigation: `mix openapi.spec.json` typically introspects without a live DB; validate first.
- **Why now:** Best effort-to-value ratio of all options.

### `64o.8` — Playwright screenshots per PR → **NOW** (with MSW)
- **Feasibility:** Med. Add Playwright alongside Vitest; run against `vite preview`; MSW for fixture data.
- **Build cost:** Med (Playwright setup + MSW handlers + CI artifact upload + PR comment).
- **Maintenance:** **Lower than feared** — full-page `page.screenshot()` doesn't depend on selectors, so it doesn't break on structure changes. MSW handlers need updating only when endpoints change.
- **Signal:** **High** — the core "see the UI without checkout" ask.
- **Why now:** Directly addresses the stated goal; screenshots are resilient to the UX churn the engineer flagged (full-page capture, not selector-bound assertions).

### `64o.7` — Per-PR Storybook preview → **NOW** (artifact v1)
- **Feasibility:** High. `build-storybook` works; no backend dep.
- **Build cost:** Low-Med. v1: build + upload as GH Actions artifact (downloadable). v2 (stretch): Chromatic for in-browser preview + visual regression.
- **Maintenance:** Low — components are more stable than full-page UX; stories already exist.
- **Signal:** Med — best for component-level changes (high overlap with `ma6` design-system adoption).
- **Why now:** Cheapest option; high value during active design-system work. Artifact v1 needs zero external accounts; Chromatic is an upgrade path.

### `64o.5` — Bruno API smoke suite → **NOW**
- **Feasibility:** High. OpenAPI endpoint exists; Bruno imports it; staging is live.
- **Build cost:** Med (bootstrap collection, env/secret handling for staging auth, `bru run` CI job).
- **Maintenance:** Low — smoke surface (health/auth/pods) is small; collection regenerable from spec.
- **Signal:** Med — external black-box HTTP check; living API docs. Overlaps ExUnit controller tests but adds real-HTTP + cross-environment value.
- **Open question:** Staging auth — does `/api/auth/dev-login` work on staging, or is a service token needed? Validate during implementation.
- **Why now:** Staging is already live; the external-HTTP layer is worth having alongside in-process ExUnit.

### `64o.1` — Playwright video of UX flows → **DEFER**
- **Feasibility:** Med (builds on `64o.8`'s Playwright+MSW).
- **Maintenance (pre-launch):** **High** — flow specs (click X → navigate → assert) break on every UX change. This is exactly the churn the engineer flagged.
- **Signal:** High, but screenshots (`64o.8`) cover the static visual review need now.
- **Why defer:** Flow churn makes maintaining video specs painful pre-launch. Revisit when UX flows stabilize (post-launch or feature-complete surface). Follow-up issue to be created.

### `64o.2` — Ephemeral review apps per PR → **DEFER**
- **Prerequisite gaps:** (1) PR builds don't push images; (2) no wildcard cert/DNS for `*.pr.fluxvale.dev`; (3) Postgres-per-PR lifecycle; (4) per-PR secret management; (5) deploy/teardown orchestration.
- **Build cost:** **High** — multi-day across CI, DNS/cert, K8s, lifecycle.
- **Maintenance (pre-launch):** **High** — every app change (migrations, env vars, secrets) is amplified across N ephemeral envs.
- **Signal:** Highest, but staging already auto-deploys from `main` (continuous preview of merged work).
- **Why defer:** Clearest "not practical yet" candidate. Revisit post-launch when (a) app is feature-stable, (b) `fluxvale-i2q` delivers wildcard-subdomain capability. Follow-up issue to be created.

---

## Recommended Phase 1 sequencing

If approved, the 4 "now" sub-tasks can proceed (their blocker `64o.4` closes on sign-off). Suggested order by effort-to-value and shared infrastructure:

1. **`64o.6` (OpenAPI diff)** — standalone, no shared infra, near-zero maintenance. Ship first.
2. **`64o.7` (Storybook artifact v1)** — standalone, self-contained. Ship in parallel with #1.
3. **`64o.8` (Playwright screenshots + MSW)** — lays Playwright+MSW groundwork. Ship next.
4. **`64o.5` (Bruno smoke)** — independent of #3; can parallelize. Validate staging auth first.

`64o.1` (video) and `64o.2` (review apps) get **follow-up issues tagged post-launch**, linked from the epic doc.

---

## Validation

- Engineer signs off on the now/defer split above (explicit go-signal).
- On sign-off: close `64o.4`; the 4 "now" sub-tasks unblock; create 2 follow-up issues for the deferred items; update epic doc status table.

---

## Addendum (2026-06-29): `64o.9` — lightweight per-PR full-stack env

The spike framed the per-PR environment choice as binary (MSW/`vite preview` **vs.** full K8s review apps). A feasibility check against the current codebase found a third option the spike did not rank: **Docker Compose inside the CI runner.** This sidesteps all three reasons `64o.2` was deferred:

| Spike's defer reason | Why it doesn't apply to compose-in-CI |
|---|---|
| No PR image push (`push: false`) | Images are **built in the runner** from the PR's working tree — no registry push, no SHA-tagged images |
| No wildcard cert/DNS for `*.pr.fluxvale.dev` | Runs on **localhost** — no DNS, no TLS |
| Postgres-per-PR + teardown maintenance | Postgres is **ephemeral per CI job** — dies with the job, no teardown logic |

Verified enablers: `FluxVale.Secrets.get/1` (`secrets.ex:108-131`) rescues the missing-fnox case and falls back to `System.get_env/1`, so all prod-required secrets resolve from compose env vars. `bin/migrate` (`rel/overlays/bin/migrate`) handles schema setup. The web image's `docker-entrypoint.sh` already injects runtime config via `/config.js`, so dev-auth can ride the same path (no build-arg needed).

**Outcome:** new sub-task `fluxvale-64o.9` ("CI compose stack for per-PR full-stack verification") created as a Phase-1 enabler. `64o.5` (Bruno) and `64o.8` (Playwright) now depend on it and repoint their targets from staging/MSW to the compose stack — so they exercise the PR's actual changes rather than `main`. `64o.2` (real review apps with subdomains + persistence) **remains deferred** post-launch; `64o.9` is the pre-launch substitute, not a replacement.
