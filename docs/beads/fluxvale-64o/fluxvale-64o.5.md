# beads Task: 64o.5 — Bruno API smoke suite

## Goal

Stand up a Bruno API collection that bootstraps from the platform's OpenAPI spec, covers smoke paths (health, auth, pods list/create), and runs via `bru run` in CI against the per-PR compose stack (`64o.9`) — giving an external black-box API check, over real HTTP, that exercises the PR's actual platform changes rather than `main` (staging).

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4` (investigation spike) — proceed only if the spike recommends "now".

Bruno's value over the existing ExUnit API tests (`pod_api_test.exs`, `auth_controller_test.exs`): an engineer-readable collection that lives in the repo, runs identically locally and in CI against any environment (staging/review/prod), doubles as living API documentation, and tests through real HTTP rather than in-process. Bruno imports OpenAPI, so the collection can be regenerated as the API evolves — key for early-days volatility.

## Decisions

- **Bootstrap from OpenAPI:** Use Bruno's OpenAPI import against the platform spec (already generated). Regeneration workflow documented so API churn doesn't rot the collection.
- **Smoke scope only (v1):** health, auth callback/dev-login, list pods, create pod. Not full coverage — that's what ExUnit is for.
- **Target environment: the per-PR compose stack (`64o.9`)**, not staging. Bruno talks directly to `http://localhost:4000` (the compose platform's mapped port) — no nginx/web involvement needed. This means the run tests the PR's actual platform code, not the continuously-deployed `main` on staging. Staging can be added later as a second Bruno environment for a post-merge smoke.
- **Auth:** dev-login path (`POST /api/auth/dev-login`) — the compose stack runs with `K8S_ENABLED=false` and dummy Authentik creds, so OIDC is bypassed.
- **CI integration:** `@usebruno/cli` (`bru run`) as a CI job, gated on platform/OpenAPI changes, runs after `64o.9`'s `compose up --wait` brings the stack healthy. Non-blocking initially, then promoted to required once green.

## Scope Boundaries

- **In:** Bruno collection + env templates, `bru run` CI workflow, regeneration docs.
- **Out:** Full API coverage (smoke only). Replacing ExUnit controller tests. Authentik OIDC flow testing (dev-login path only).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation), `64o.9` (compose stack — provides the live platform target)
- OpenAPI: platform auto-generated spec (consumed by `apps/web` `npm run generate-types`)
- Existing API tests: `apps/platform/test/flux_vale_web/controllers/{pod_api,auth_controller}_test.exs`
- Bruno CLI: https://github.com/usebruno/bruno (npm `@usebruno/cli`)

## Validation

- `bru run` succeeds locally against a running platform.
- CI job runs `bru run` against the compose platform (`http://localhost:4000`) and reports pass/fail on the PR.
- Collection regenerates cleanly from an updated OpenAPI spec (documented command).

## Completion

- **Status:** Planning
- **Claimed at:** —
