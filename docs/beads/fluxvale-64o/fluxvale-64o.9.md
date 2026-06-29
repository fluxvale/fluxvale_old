# beads Task: 64o.9 — CI compose stack for per-PR full-stack verification

## Goal

Stand up a Docker Compose stack that brings up Postgres + platform + web inside the CI runner per PR, so that Bruno (`64o.5`) and Playwright (`64o.8`) run against the PR's **actual full-stack changes** rather than against staging (main) or a mocked frontend.

## Context

Phase-1 enabler in the Dev Verification Automation epic (`fluxvale-64o`). Bridges a gap the spike (`64o.4`) left open: the spike deferred ephemeral review apps (`64o.2`) for three reasons — (1) no PR image push, (2) no wildcard cert/DNS, (3) Postgres-per-PR + teardown maintenance. It then routed the Phase-1 "now" tasks to cheaper targets: Bruno → staging (tests `main`, not the PR), Playwright → frontend-only with MSW.

This task is the lightweight middle path the spike did not rank. It sidesteps all three defer reasons by building images **inside the CI runner** (no registry push), using **localhost** (no DNS/cert), and running Postgres **ephemeral per job** (no teardown logic — the job's container goes away when CI ends). `64o.2` (real review apps with subdomains + persistence) remains deferred post-launch; `64o.9` is the pre-launch substitute.

Feasibility is verified against the current codebase (see Decisions — every claim is grounded in a file/line reference). No architectural blockers were found.

## Decisions

### Build images in-runner, not from the registry
The spike's "no PR image push" gap (`push: false` in `web-build.yml:55` / `platform-build.yml:53`) does not apply: compose-in-CI builds the images from each PR's working tree with `docker build`, tags them locally, and references them by name in `docker-compose.ci.yml`. No `docker push`, no registry auth, no SHA-tagged images needed. `ubuntu-latest` runners ship with Docker + Compose v2 preinstalled.

### Platform secrets: rely on the existing fnox fallback
`FluxVale.Secrets.get/1` (`apps/platform/lib/flux_vale/secrets.ex:50`) calls fnox in prod, but `fetch_from_fnox/1` (`secrets.ex:108`) rescues `ErlangError` when the `fnox` binary is absent and falls back to `System.get_env/1` (`secrets.ex:127-131`). The runtime image (`debian:bookworm-slim`) does not install fnox, so **all required secrets resolve from compose env vars with no code change.** Confirmed by reading `secrets.ex` end-to-end.

`config/runtime.exs` hard-requires `DATABASE_URL`, `SECRET_KEY_BASE`, `POSTMARK_API_KEY`, `AUTHENTIK_CLIENT_ID`, `AUTHENTIK_CLIENT_SECRET` in the `:prod` block. In compose these become env vars with dummy values — the dev-login path (`POST /api/auth/dev-login`) bypasses OIDC and sends no email, so dummy Authentik/Postmark values never get exercised. `K8S_ENABLED=false` disables the K8s client (no kubeconfig in compose).

### Migrations: solved by the existing release overlay
`bin/migrate` (`apps/platform/rel/overlays/bin/migrate`) calls `FluxVale.Release.migrate`. The compose platform service runs `bin/migrate` before `bin/server`, against the ephemeral Postgres. No new migration tooling.

### Web dev-auth: runtime config injection (option b)
The web image's `docker-entrypoint.sh` already writes a runtime `/config.js` consumed by `window.__FLUXVALE_CONFIG__` (`apps/web/src/api/auth-config.ts:3`). Extend this pattern rather than adding a build-arg:
- Add an `AUTH_MODE` field to the config object written by `docker-entrypoint.sh`.
- `auth-config.ts` derives `isDevAuth` from `runtimeConfig?.AUTH_MODE === "dev"` (ahead of the build-time `import.meta.env.VITE_AUTH_MODE`), so a single image build can run in either OIDC or dev-login mode depending on the env var the compose service sets.

This matches the existing runtime-injection pattern (already used for `AUTHENTIK_BASE_URL` / `APP_DOMAIN`) and avoids producing per-variant images.

### Web nginx: CI-specific proxy config (do NOT touch prod nginx)
The current `apps/web/nginx.conf` has **no** `/api/` or `/auth/` proxy — in production, Traefik routes those paths to the platform before traffic reaches nginx. Playwright drives a real browser against the web origin, so the SPA's relative `/api/*` calls must be proxied to the platform container. The fix is a **CI-only nginx.conf mounted via a compose volume** — `apps/web/nginx.ci.conf` (or `infra/ci/nginx.conf`) adds:
```
location /api/ { proxy_pass http://platform:4000; }
location /auth/ { proxy_pass http://platform:4000; }
```
The production `nginx.conf` is untouched. Bruno does not need this (it talks to `platform:4000` directly).

### Bruno target: compose platform (not staging)
`64o.5` repoints its `bru run` target from staging to `http://localhost:4000` (the compose platform's mapped port). Staging remains a useful post-merge smoke target and can be added as a second Bruno environment later, but the per-PR run uses the compose stack so it tests the PR's changes.

### Playwright target: compose web origin
`64o.8` repoints from `vite preview` + MSW to the compose web origin (`http://localhost:3000`) behind the CI nginx proxy. MSW is no longer required for fixture data — the real platform + Postgres serve real responses.

## Scope Boundaries

**In:**
- `docker-compose.ci.yml` (postgres + platform + web, healthchecks, dependency order, dummy env).
- CI nginx config (proxy `/api/`, `/auth/` → `platform:4000`).
- `docker-entrypoint.sh` + `auth-config.ts` changes to carry `AUTH_MODE` at runtime.
- CI workflow job: build → `compose up -d --wait` → run consumers → `compose down`.

**Out:**
- Persistent environments / clickable review URLs (that's `64o.2`, still deferred).
- Wildcard DNS / TLS certs (not needed — localhost).
- Registry image push (not needed — in-runner builds).
- The Bruno collection itself (`64o.5`) and the Playwright suite itself (`64o.8`) — this task delivers the **stack** they consume.

## References

- Parent epic: `fluxvale-64o`
- Consumed by: `64o.5` (Bruno), `64o.8` (Playwright)
- Spike: `64o.4` (findings at `docs/beads/fluxvale-64o/fluxvale-64o.4-spike-findings.md`)
- Sidesteps the defer reasons for: `64o.2` (remains deferred for the subdomain + persistence case)
- Platform Dockerfile: `apps/platform/Dockerfile` (multi-stage, `bin/server` entrypoint)
- Platform runtime: `apps/platform/config/runtime.exs` (prod secret requirements)
- Secrets fallback: `apps/platform/lib/flux_vale/secrets.ex:108-131`
- Migrations: `apps/platform/rel/overlays/bin/migrate`
- Web Dockerfile: `apps/web/Dockerfile`; entrypoint `apps/web/docker-entrypoint.sh`; nginx `apps/web/nginx.conf`
- Web auth config: `apps/web/src/api/auth-config.ts`
- Dev-login: `POST /api/auth/dev-login` (see root `AGENTS.md`)

## Validation

- On a representative PR, the CI job brings up the compose stack and both `http://localhost:4000` (platform) and `http://localhost:3000` (web) respond.
- `bin/migrate` runs cleanly against the ephemeral Postgres.
- `POST /api/auth/dev-login` against the compose platform returns 200 and sets a session cookie (proving dev-auth works end-to-end through nginx).
- `compose down` leaves no residue (ephemeral).

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-29
- **Merged via:** PR #234
- **Outcome:** Docker Compose stack (Postgres + platform + web) that builds in the CI runner per PR, with nginx proxy, runtime dev-auth, ENABLE_DEV_ROUTES build arg, and a reusable Smoke Tests workflow. All CI checks green.
- **Plan merged at:** 2026-06-29
- **Plan merged via:** PR #233
- **Implemented at:** 2026-06-29
- **Implementation PR:** PR #234

### Implementation decisions discovered during build

- **Health endpoint path:** the platform's health check is at `/api/health` (under `scope "/api"` in the router), not `/health`. CI curl commands and the nginx proxy use the correct path.
- **IPv4 for CI curl commands:** Docker publishes ports on IPv4 `0.0.0.0` only. Bandit listens on IPv6 `::`. `curl http://localhost:port` resolves to `::1` (IPv6 loopback) on the runner and fails. All CI curl commands use `127.0.0.1` to force IPv4.
- **Postgres healthcheck:** `pg_isready -U fluxvale` defaults to database name = username. Must use `-d fluxvale_dev` to hit the correct database.
- **ENABLE_DEV_ROUTES build arg:** the dev-login route (`POST /api/auth/dev-login`) is guarded by `Application.compile_env(:flux_vale, :dev_routes)`, which is a compile-time check. The prod release doesn't include the route. Added a Docker build arg `ENABLE_DEV_ROUTES` (default `false`) that conditionally sets `dev_routes: true` in `config/prod.exs`. CI passes `ENABLE_DEV_ROUTES=true`; production builds are unaffected.
- **Web healthcheck:** BusyBox `wget --spider` on `localhost` was unreliable in the nginx container. Switched to `CMD-SHELL` with `wget -q -O /dev/null http://127.0.0.1/ || exit 1` and added `start_period: 10s`.
