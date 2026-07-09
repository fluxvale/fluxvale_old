# FluxVale API Smoke (Bruno)

External black-box API smoke suite. Runs over real HTTP against the per-PR
Docker Compose stack (`docker-compose.ci.yml`), so it exercises the PR's actual
platform changes rather than continuously-deployed `main` on staging.

## Layout

Folders are organized by API resource (kebab-case), and requests are kebab-case
`.bru` files with the human-readable name in each file's `meta.name`.

```
bruno/
├── bruno.json               # collection config
├── environments/
│   ├── ci.bru               # CI compose stack (http://localhost:4000)
│   └── local.bru            # local dev (http://localhost:4000)
├── auth/                    # dev-login, get-me
├── clusters/                # list-clusters
├── domains/                 # list-domains, create-domain
├── health/                  # get-health
└── pods/                    # list-pods, create-pod
```

All requests hit the **platform directly** on `:4000`, not the nginx proxy on
`:3000` (the nginx routing is covered by the existing compose smoke checks and,
later, by Playwright).

### Run order and inputs

Each request is a standalone smoke check. There is no inter-request variable
chaining — dynamic values are supplied by the runner, not extracted by sibling
requests. Bruno runs folders alphabetically, then requests within a folder by
`seq`, which naturally runs `auth` (login) before the authenticated folders.

- **Session cookie:** `auth/dev-login` runs first (alphabetically) and the cookie
  jar carries the session to every later authenticated request. This is just
  normal session auth, not a hidden coupling.
- **`clusterId`:** `pods/create-pod` references `{{clusterId}}`, which the runner
  resolves from the seeded `eu-default` cluster and passes via
  `--env-var clusterId=<id>` (see below). `clusters/list-clusters` is a pure
  read-only check — it no longer feeds `create-pod`.
- **`podId`:** `domains/create-domain` references `{{podId}}`, which the runner
  resolves by creating a smoke pod on the resolved cluster and passes via
  `--env-var podId=<id>`. `domains/list-domains` is a pure read-only check.

Because nothing depends on extraction side-effects, requests can be run
individually or in any folder grouping.

## Auth model

The suite uses the dev-login bypass (`POST /api/auth/dev-login`), which is
compiled into the compose platform image via the `ENABLE_DEV_ROUTES=true` build
arg. Bruno's cookie jar is enabled by default, so the session cookie set by
`Dev Login` is sent automatically by `Get Me`, `List Pods`, `List Clusters`, and
`Create Pod`.

## Running locally

```bash
# 1. Bring up the full stack (seeds the eu-default cluster + catalog)
docker compose -f docker-compose.ci.yml up -d --build --wait

# 2. Install the Bruno CLI (one-time)
npm install -g @usebruno/cli@3.5.0

# 3. Resolve the seeded cluster id + a smoke pod id and run the suite
cd bruno
CLUSTER_ID=$(curl -sf -X POST http://localhost:4000/api/auth/dev-login -c /tmp/ck >/dev/null \
  && curl -sf http://localhost:4000/api/json/clusters -b /tmp/ck | jq -r '.data[0].id')
POD_ID=$(curl -sf -X POST http://localhost:4000/api/json/pods -b /tmp/ck \
  -H 'Content-Type: application/vnd.api+json' -H 'Accept: application/vnd.api+json' \
  -d "{\"data\":{\"type\":\"pod\",\"attributes\":{\"name\":\"Bruno Domain Smoke Pod\",\"image\":\"nginx:alpine\",\"port\":80,\"cluster_id\":\"$CLUSTER_ID\"}}}" \
  | jq -r '.data.id')
bru run -r --env-file environments/local.bru --env-var clusterId=$CLUSTER_ID --env-var podId=$POD_ID
cd ..

# 4. Tear down
docker compose -f docker-compose.ci.yml down -v
```

> Bruno auto-detects the collection from the current working directory, so the
> suite must be run from inside `bruno/`. The `-r` flag is required because the
> requests live in subfolders (`auth/`, `clusters/`, `health/`, `pods/`).

To run a single folder or request, pass its path (still from inside `bruno/`):

```bash
bru run pods
```

## Running in CI

The `smoke-tests` GitHub Actions job runs, after the compose stack is healthy:

```bash
# resolve the seeded cluster id + smoke pod id for create-pod / create-domain
curl -sf -X POST http://127.0.0.1:4000/api/auth/dev-login -c /tmp/cookies >/dev/null
CLUSTER_ID=$(curl -sf http://127.0.0.1:4000/api/json/clusters -b /tmp/cookies | jq -r '.data[0].id')
POD_ID=$(curl -sf -X POST http://127.0.0.1:4000/api/json/pods -b /tmp/cookies \
  -H 'Content-Type: application/vnd.api+json' -H 'Accept: application/vnd.api+json' \
  -d "{\"data\":{\"type\":\"pod\",\"attributes\":{\"name\":\"Bruno Domain Smoke Pod\",\"image\":\"nginx:alpine\",\"port\":80,\"cluster_id\":\"$CLUSTER_ID\"}}}" \
  | jq -r '.data.id')

npm install -g @usebruno/cli@3.5.0
cd bruno && bru run -r --env-file environments/ci.bru --env-var clusterId=$CLUSTER_ID --env-var podId=$POD_ID
```

The `bruno/**` path is included in the `smoke-tests` change filter in
`.github/workflows/ci.yml`, so edits to the collection trigger the run.

The Bruno step is initially non-fatal (`continue-on-error: true`) and is
promoted to a required gate once it is reliably green.

## Bootstrapping / re-importing from OpenAPI

The platform spec is served dynamically at
`http://localhost:4000/api/json/open_api` (via `open_api_spex` + AshJsonApi).
This collection was scaffolded once from that spec and is then **hand-maintained**
— the smoke surface is small (8 requests), so a full regen-on-every-change loop
is not worth the tooling friction.

To re-scaffold from the spec (e.g. after a large API shift), use the Bruno
desktop app:

1. Start the platform: `cd apps/platform && mix phx.server`
2. In the Bruno app: create a collection → **Import** → **OpenAPI** → point it at
   `http://localhost:4000/api/json/open_api`.
3. Cherry-pick the generated requests back into this collection's folders.

The CLI importer (`bru import openapi ...`) can also be used, but the desktop
importer produces cleaner scaffolding and is the recommended path.

## Validation gates

- `bru run` succeeds locally against the running compose stack.
- The CI `smoke-tests` job runs `bru run` and reports pass/fail on the PR.
- `Create Pod` returns 201 (proves the seed step ran and the session/JSON:API
  flow works end to end).
- `Create Domain` returns 201 with `status: pending` (proves the domains mount
  path, the `pod_id`-as-attribute contract, and the create wire format the
  frontend's `useCreateDomain` depends on). The verify/delete action logic is
  covered by the platform test suite (`fluxvale-i2q.5`); this smoke tier
  verifies the read + create wire contracts the UI calls directly.

Related: `fluxvale-64o.5`, epic `fluxvale-64o`.
