# beads Task: 64o.5 — Bruno API smoke suite

## Goal

Stand up a Bruno API collection that bootstraps from the platform's OpenAPI spec, covers smoke paths (health, auth, pods list/create), and runs via `bru run` in CI against the staging environment — giving an external black-box API check alongside the in-process ExUnit controller tests.

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4` (investigation spike) — proceed only if the spike recommends "now".

Bruno's value over the existing ExUnit API tests (`pod_api_test.exs`, `auth_controller_test.exs`): an engineer-readable collection that lives in the repo, runs identically locally and in CI against any environment (staging/review/prod), doubles as living API documentation, and tests through real HTTP rather than in-process. Bruno imports OpenAPI, so the collection can be regenerated as the API evolves — key for early-days volatility.

## Decisions

- **Bootstrap from OpenAPI:** Use Bruno's OpenAPI import against the platform spec (already generated). Regeneration workflow documented so API churn doesn't rot the collection.
- **Smoke scope only (v1):** health, auth callback/dev-login, list pods, create pod. Not full coverage — that's what ExUnit is for.
- **Target environment:** staging (FluxCD `infra/flux/staging/`). Use environment files (`.bru`) for secrets; never commit credentials.
- **CI integration:** `@usebruno/cli` (`bru run`) as a CI job, gated on platform/OpenAPI changes, runs against staging URL. Non-blocking initially, then promoted to required once green.

## Scope Boundaries

- **In:** Bruno collection + env templates, `bru run` CI workflow, regeneration docs.
- **Out:** Full API coverage (smoke only). Replacing ExUnit controller tests. Authentik OIDC flow testing (dev-login path only).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation)
- OpenAPI: platform auto-generated spec (consumed by `apps/web` `npm run generate-types`)
- Existing API tests: `apps/platform/test/flux_vale_web/controllers/{pod_api,auth_controller}_test.exs`
- Staging: `infra/flux/staging/`
- Bruno CLI: https://github.com/usebruno/bruno (npm `@usebruno/cli`)

## Validation

- `bru run` succeeds locally against a running platform.
- CI job runs `bru run` against staging and reports pass/fail on the PR.
- Collection regenerates cleanly from an updated OpenAPI spec (documented command).

## Completion

- **Status:** Planning
- **Claimed at:** —
