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
├── health/                  # get-health
└── pods/                    # list-pods, create-pod
```

All requests hit the **platform directly** on `:4000`, not the nginx proxy on
`:3000` (the nginx routing is covered by the existing compose smoke checks and,
later, by Playwright).

### Run order

Bruno runs folders alphabetically, then requests within a folder by `seq`. The
folder names are deliberately lowercase so the resolved order satisfies the
suite's two dependencies without any scripting:

1. `auth` → `dev-login` sets the session cookie (cookie jar persists across all
   later folders).
2. `clusters` → `list-clusters` extracts `clusterId` into a runtime var
   (`vars:post-response`), which also persists across folders.
3. `health`, then `pods` → `create-pod` consumes both the cookie and
   `{{clusterId}}`.

If you rename a folder, keep `auth` first and `clusters` before `pods`, or the
cookie / `clusterId` chains break.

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

# 3. Run the suite against the platform
bru run -r --env-file environments/local.bru
cd ..

# 4. Tear down
docker compose -f docker-compose.ci.yml down -v
```

> Bruno auto-detects the collection from the current working directory, so the
> suite must be run from inside `bruno/`. The `-r` flag is required because the
> requests live in subfolders (`Health/`, `Auth/`, `Pods/`).

To run a single folder or request, pass its path (still from inside `bruno/`):

```bash
bru run Auth
```

## Running in CI

The `smoke-tests` GitHub Actions job runs, after the compose stack is healthy:

```bash
npm install -g @usebruno/cli@3.5.0
cd bruno && bru run -r --env-file environments/ci.bru
```

The `bruno/**` path is included in the `smoke-tests` change filter in
`.github/workflows/ci.yml`, so edits to the collection trigger the run.

The Bruno step is initially non-fatal (`continue-on-error: true`) and is
promoted to a required gate once it is reliably green.

## Bootstrapping / re-importing from OpenAPI

The platform spec is served dynamically at
`http://localhost:4000/api/json/open_api` (via `open_api_spex` + AshJsonApi).
This collection was scaffolded once from that spec and is then **hand-maintained**
— the smoke surface is small (5 requests), so a full regen-on-every-change loop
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

Related: `fluxvale-64o.5`, epic `fluxvale-64o`.
