# fluxvale-kyd — Staging web APP_DOMAIN points to control plane (.com) instead of customer apps (.app)

**Priority:** P1 · **Type:** bug · **Ships with:** `fluxvale-bbt` (same PR)

## Goal

Fix the staging web deployment's `APP_DOMAIN` env var from
`staging.fluxvale.com` (the control plane / `PHX_HOST` value) to
`staging.fluxvale.app` (the customer-app domain), so pod detail/list/card UI
components render the correct pod URL. Today the UI shows
`long-morning-0747.staging.fluxvale.com` (which doesn't resolve) instead of
`long-morning-0747.staging.fluxvale.app`.

## Context

Surfaced during the `fluxvale-ozu.6` staging E2E (2026-07-22). After deploying
a Kavita pod, the engineer clicked the URL in the pod detail page and got a
DNS error — the UI had constructed `long-morning-0747.staging.fluxvale.com`
when the real URL is `.staging.fluxvale.app`.

Root cause is a copy-paste error in `infra/flux/staging/kustomization.yaml:47`.
The staging overlay correctly sets the platform deployment's
`APP_DOMAIN=staging.fluxvale.app` (lines 28, 33) but the web deployment's
`APP_DOMAIN=staging.fluxvale.com` (line 47) — someone reused the `PHX_HOST`
value when writing the web patch.

The frontend reads `APP_DOMAIN` via `window.__FLUXVALE_CONFIG__` (injected by
`apps/web/docker-entrypoint.sh` from the env var) into `config.domain`
(`apps/web/src/config.ts`). Every pod-URL construction site uses
`${pod.subdomain}.${config.domain}`:
- `apps/web/src/pages/pods/[id].tsx:213`
- `apps/web/src/features/pods/components/PodCard.tsx:28`
- `apps/web/src/features/domains/components/DomainCard.tsx:36-37`

So fixing the env var fixes all call sites; no app code changes needed.

## Decisions

- **One-line source fix only in this PR.** Change
  `infra/flux/staging/kustomization.yaml:47` from `staging.fluxvale.com` to
  `staging.fluxvale.app`. No other change.
- **Flux auto-syncs this change.** Unlike `bbt` (where `cert-manager/**`
  isn't in Flux's source tree), the staging overlay IS Flux-managed via
  `infra/flux/kustomization.yaml`. After merge, Flux's `image-automation`
  controller re-applies the overlay on its normal sync cadence (~5 min for
  the `flux-system` kustomization). No manual live-apply required for `kyd`
  — but we'll verify post-merge anyway as part of the bbt live-apply
  session.
- **No app code change.** The frontend already reads the env var dynamically;
  fixing the source value is sufficient.
- **Same PR as `bbt`.** Both are 1-line YAML fixes that block the same thing
  (browser access to staging pods). Splitting would force two review cycles
  for no benefit. The live-apply session after merge validates both at once.
- **⚠️ Live server execution required for verification (post-merge).**
  Verification needs to (a) confirm Flux synced the new env to the web pod,
  (b) reload the UI and confirm the URL is now `.app`. Per AGENTS.md Live
  Server Execution Rule, the verification commands are read-only (`kubectl
  get`, browser observation) and don't mutate state, so the rule doesn't
  gate them — but the bundled `bbt` live-apply DOES require permission, so
  we run them together.

## Scope Boundaries

**In scope:** 1-line YAML change to flip `APP_DOMAIN` value.
**Out of scope:** refactoring the URL construction in the frontend;
consolidating the staging/prod APP_DOMAIN definitions; adding a regression
test for the env-var-to-URL chain.

## References

- Surfaced in: `fluxvale-ozu.6` closeout E2E (2026-07-22)
- Source file: `infra/flux/staging/kustomization.yaml:47`
- Frontend URL sites:
  - `apps/web/src/config.ts` (reads `window.__FLUXVALE_CONFIG__.APP_DOMAIN`)
  - `apps/web/src/pages/pods/[id].tsx:213`
  - `apps/web/src/features/pods/components/PodCard.tsx:28`
  - `apps/web/src/features/domains/components/DomainCard.tsx:36-37`
- Companion fix: `fluxvale-bbt` (cert issuer)
- Context for the `.com` vs `.app` split: `docs/beads/fluxvale-i2q.md:81-83`

## Validation

**PR-side (offline, runs in CI):**
- `yamllint` on changed YAML.
- `kubectl kustomize infra/flux/staging/` builds cleanly and the rendered
  Deployment's env contains `APP_DOMAIN: staging.fluxvale.app` (not `.com`).

**Live verification (post-merge, after Flux syncs):**
- `kubectl -n fluxvale-staging get deployment fluxvale-web -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="APP_DOMAIN")].value}'`
  returns `staging.fluxvale.app`.
- Browser: pod detail/list pages render URLs as `<slug>.staging.fluxvale.app`
  (not `.com`).
- Combined with `bbt`, the URL is reachable in a browser without TLS/HSTS
  error.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-22
- **Merged via:** PR #316 — https://github.com/fluxvale/fluxvale/pull/316
- **Outcome:** Source fix shipped (1-line `APP_DOMAIN` swap in `infra/flux/staging/kustomization.yaml:47`). Flux auto-syncs the env var to the web deployment on the next reconcile. UI pod-URL construction sites (`PodCard.tsx`, `[id].tsx`, `DomainCard.tsx`) all read the corrected value via `config.domain`; no app code change needed.
