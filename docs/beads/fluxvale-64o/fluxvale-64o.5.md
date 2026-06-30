# beads Task: 64o.5 — Bruno API smoke suite

## Goal

Stand up a Bruno API collection that bootstraps from the platform's OpenAPI spec, covers smoke paths (health, auth, pods list/create), and runs via `bru run` in CI against the per-PR compose stack (`64o.9`) — giving an external black-box API check, over real HTTP, that exercises the PR's actual platform changes rather than `main` (staging).

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). The spike (`64o.4`, closed) recommended **NOW**. The compose stack enabler (`64o.9`, merged via PR #234) is in place: `docker-compose.ci.yml` + `.github/workflows/smoke-tests.yml` bring up Postgres + platform + web and already run curl-based smoke checks through the nginx proxy at `:3000`.

Bruno's value over the existing ExUnit API tests (`pod_api_test.exs`, `auth_controller_test.exs`): an engineer-readable collection that lives in the repo, runs identically locally and in CI, doubles as living API documentation, and tests through real HTTP rather than in-process. Bruno imports OpenAPI, so the collection can be re-scaffolded as the API evolves.

## Decisions

### Collection layout & target

- **Location:** `bruno/` at the repo root (sibling to `docker-compose.ci.yml`). Discoverable; not buried under an app since it tests the platform as a black box.
- **Target host:** platform **direct** at `http://localhost:4000` — NOT through the nginx proxy at `:3000`. Bruno's job is API smoke (platform behavior); the existing curl smoke already covers nginx routing. Matches the task description.
- **Content-Type:** JSON:API requests (`/api/json/*`) must send `application/vnd.api+json` (the `:api` pipeline + AshJsonApi require it). Set as a collection-level header where applicable.

### OpenAPI import — one-time scaffold, then hand-maintain

- **Refinement of the original decision.** The spec is dynamic, served at `/api/json/open_api` (`ash_json_api_router.ex:10`, `open_api: "/open_api"`). Bruno's OpenAPI import is primarily a GUI feature; for a 4–5 request smoke subset, a full regen-on-every-change pipeline is overkill and fights the tooling.
- **Approach:** one-time import (via the Bruno app: Collection → Import → OpenAPI against `http://localhost:4000/api/json/open_api`) to scaffold the request files; then **hand-maintain** the smoke subset. Document the import command so the collection can be re-scaffolded when the API shifts meaningfully. This satisfies "collection regenerates cleanly" (validation gate) without a brittle CI regen loop.

### Smoke scope (6 requests)

| # | Request | Auth | Notes |
|---|---|---|---|
| 1 | `GET /api/health` | none | public (`router.ex:38-40`); doubles as the readiness check |
| 2 | `POST /api/auth/dev-login` | none | dev-only route (`router.ex:57-62`); sets session cookie; enabled in compose via `ENABLE_DEV_ROUTES=true` build arg |
| 3 | `GET /api/me` | session | asserts `dev@fluxvale.com` (`router.ex:45`) |
| 4 | `GET /api/json/clusters` | session | read-only check; asserts the seeded `eu-default` cluster |
| 5 | `GET /api/json/pods` | session | returns empty list for the fresh dev user (`AshJsonApiRouter`) |
| 6 | `POST /api/json/pods` | session | create — `cluster_id` supplied by the runner via `--env-var` (see below) |

- **Auth flow:** Bruno cookie jar. `dev-login` sets the session cookie; the later authenticated requests reuse it. No token juggling.
- **Out of scope:** full CRUD, lifecycle actions (deploy/stop/start), OIDC flow. ExUnit covers depth; Bruno covers breadth.

### ⚠️ Seed requirement — compose stack must seed

- **Finding:** `docker-compose.ci.yml:51` runs `bin/migrate && exec bin/server`. There is **no seed step**. `bin/seed` exists (`rel/overlays/bin/seed` → `FluxVale.Release.seed` → `FluxVale.Seeds.run()`) but is not invoked.
- **Consequence:** the seeded `eu-default` cluster (`seeds.ex:58-71`) and catalog do not exist in the compose stack. Request #5 (create pod) needs a valid `cluster_id`; without seeding it returns 400.
- **Decision:** change the compose platform entrypoint to `bin/migrate && bin/seed && exec bin/server`. Idempotent (`Seeds.run` is get-or-create). This is a small, justified enhancement to the `64o.9` deliverable and also benefits `64o.8` (Playwright needs realistic catalog data to render Dashboard/Pods). Flagged in the PR description.
- **Pod-create `cluster_id`:** supplied by the runner. The smoke job resolves the seeded `eu-default` cluster's id (curl + jq) and passes it to `bru run` via `--env-var clusterId=<id>`, so `create-pod` stays a standalone request with no inter-request coupling. (An earlier `vars:post-response` chain and a `bru.sendRequest` pre-request were both tried and rejected — see Bruno CLI specifics.)

### CI integration

- **Augment the existing `smoke-tests.yml`** (do not create a parallel workflow). Keep the `curl /api/health` readiness-wait loop — it is the wait-for-ready gate, not a smoke assertion. After readiness, run `bru run` against `:4000`.
- **Subsume the curl smoke steps:** the existing curl `dev-login` / `/api/me` / nginx-proxy checks become redundant once Bruno covers them. Remove them; Bruno becomes THE smoke suite. (The nginx-proxy routing is still implicitly exercised by the web healthcheck in compose.)
- **Non-blocking initially:** the `bru run` step uses `continue-on-error: true` until green across several PRs, then promoted to required (drop the guard). Note the smoke job is already wired into `ci-complete` (`ci.yml:362-369`), so once the guard drops, failures gate CI automatically.
- **Gating filter:** add `bruno/**` to the `smoke-tests` paths-filter in `ci.yml:44-49` so collection changes trigger the run. (Filter already covers `apps/platform/**`, `docker-compose.ci.yml`, `.github/workflows/smoke-tests.yml`.)
- **Install:** `npm install -g @usebruno/cli@3.5.0` (exact pin) in the job; the job resolves the cluster id and runs `bru run -r --env-file environments/ci.bru --env-var clusterId=<id>` from `bruno/`.

### Environments

- `bruno/environments/ci.bru` — `baseUrl: http://localhost:4000`. The only env for v1 (staging env is a post-merge follow-up, out of scope).
- No secrets in env files; dev-login needs none.

### Bruno CLI specifics (discovered during implementation, validated against `@usebruno/cli` v3.5.0)

- **Recursion flag required:** requests live in subfolders (`auth/`, `clusters/`, `health/`, `pods/`), so the run command needs `-r`. The collection auto-detects from CWD, so the suite runs from inside `bruno/`: `bru run -r --env-file environments/ci.bru --env-var clusterId=<id>`.
- **Run order / inputs:** within a directory, Bruno runs folders alphabetically then requests by `seq`. Folders are organized by API resource (lowercase) — `auth`, `clusters`, `health`, `pods`. Each request is a **standalone** smoke check with no inter-request variable coupling: the session cookie from `auth/dev-login` flows via the cookie jar (normal auth), and `pods/create-pod`'s `{{clusterId}}` is supplied by the runner via `--env-var` (resolved from the seeded cluster), not extracted by a sibling request. A `vars:post-response` chain (list-clusters → create-pod) and a self-contained pre-request (`bru.sendRequest`) were both tried and rejected: the former couples two otherwise-independent requests; the latter fails because `sendRequest` does not share the run's cookie jar, so the auth-filtered clusters endpoint returns empty. `--env-var` keeps the collection declarative and engineer-readable with no context.
- **Assertion/var syntax is `res.`, not `$res.`:** the CLI runtime evaluates assertion LHS and `vars:*` values as JS expressions with `res` (from `createResponseParser`, where `res.body` is the **parsed** JSON) in scope. The `$res` token is GUI-only. So assertions are `res.status: 200` / `res.body.data.email: dev@fluxvale.com`, and array indexing works (`res.body.data[0].id`).
- **JSON body lives in its own `body:json { }` block**, separate from the `post { body: json }` type marker in the method block.
- **Version pinned in CI via `npm install -g @usebruno/cli@3.5.0`** (exact pin, not a floating range, for determinism during the rollout).

## Scope Boundaries

- **In:** `bruno/` collection (6 requests + 2 envs + `bruno.json` + README), `bru run` step in `smoke-tests.yml`, `bruno/**` in ci.yml filter, seed step in `docker-compose.ci.yml`, regen/import docs.
- **Out:** Full API coverage. Replacing ExUnit controller tests. OIDC flow testing. A staging Bruno environment (post-merge follow-up). Auto-regen of the collection in CI.

## Live Server Execution

None. All execution is local (developer machine) or in CI (ephemeral compose stack on the GitHub Actions runner). No remote/live-server commands.

## References

- Parent epic: `fluxvale-64o`
- Depends on (closed): `64o.4` (spike → NOW), `64o.9` (compose stack, PR #234)
- Compose stack: `docker-compose.ci.yml`
- Existing smoke job: `.github/workflows/smoke-tests.yml`; orchestrator: `.github/workflows/ci.yml:194-201` (call), `ci.yml:44-49` (filter)
- Routes: `apps/platform/lib/flux_vale_web/router.ex`; JSON:API router: `ash_json_api_router.ex:8-10` (domains: Infrastructure, Catalog; `open_api: "/open_api"`)
- OpenAPI consumer (web): `apps/web/package.json` `generate-types` → `http://localhost:4000/api/json/open_api`
- Seeds: `apps/platform/lib/flux_vale/seeds.ex`; `bin/seed` overlay → `rel/overlays/bin/seed`
- Existing API tests (reference for payloads/status codes): `apps/platform/test/flux_vale_web/controllers/pod_api_test.exs`
- Bruno CLI: https://github.com/usebruno/bruno (`@usebruno/cli`)

## Validation

Validated end-to-end against the real compose stack (Docker daemon available locally):

- `docker compose -f docker-compose.ci.yml up -d --build --wait` brings the stack healthy; `bin/seed` runs in the entrypoint and exposes the `eu-default` cluster.
- `bru run -r --env-file environments/ci.bru --env-var clusterId=<id>` → **6/6 requests pass, 11/11 assertions pass** (health, dev-login, /api/me cookie flow, list clusters, list pods, create pod returning 201).
- `clusterId` is resolved by the runner (curl + jq against the seeded cluster) and passed via `--env-var`; `create-pod` interpolates `{{clusterId}}` into its JSON body. No inter-request var coupling.
- Workflow + compose YAML validated as syntactically valid.
- CI gating exercised on the PR itself — `smoke-tests` job passed (4m) across all revision commits.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-30
- **Closed at:** 2026-06-30
- **Merged via:** PR #235
- **Outcome:** Bruno API smoke suite (`bruno/`) running in the `smoke-tests` CI job against the per-PR compose stack. 6 standalone requests (health, dev-login, get-me, list-clusters, list-pods, create-pod) organized by API resource; `create-pod`'s `cluster_id` supplied by the runner via `--env-var`. Compose entrypoint now runs `bin/seed`. Bruno step non-fatal for rollout. Staging/prod target deferred pending a service-token auth path.
