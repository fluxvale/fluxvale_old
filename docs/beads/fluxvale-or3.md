# beads Task: or3 — Investigate empty OpenAPI paths from AshJsonApi spec

## Goal

Root-cause why the AshJsonApi OpenAPI spec at `/api/json/open_api` emits **no per-resource paths** (only the JSON:API error `components`), so that `npm run generate-types` produces an empty `types.ts`. Produce findings + a scoped fix recommendation, and decide whether to expand into an epic.

## Context

- The web `generate-types` script fetches the **live** spec: `openapi-typescript http://localhost:4000/api/json/open_api -o src/api/types.ts` (`apps/web/package.json:20`).
- `AshJsonApiRouter` (`apps/platform/lib/flux_vale_web/ash_json_api_router.ex`) serves it via `use AshJsonApi.Router, domains: [FluxVale.Infrastructure, FluxVale.Catalog], open_api: "/open_api"`.
- The resulting `apps/web/src/api/types.ts` has `paths = Record<string, never>` and `operations = Record<string, never>` — only the JSON:API error envelope (`components.schemas.error/errors/link/links`) survives. None of the resources (pods, app_versions, etc.) appear.
- The team works around this by hand-maintaining bridge types: `apps/web/src/api/catalog-types.ts`, `apps/web/src/api/pod-types.ts` (both docstrings call out the gap).
- Triggered by `fluxvale-1pc.3`: the frontend needs a type for `configurable_env_vars`, and rather than extend the hand-maintained workaround we're fixing the generator.

## Decisions

- **Investigation-first, then expand.** Per the `create-epic` guidance, the fix scope depends entirely on the root-cause finding (could be a one-line config change or a larger per-resource effort). So this is a single task now; an epic (backend fix → regen types → CI guard) is proposed only if findings warrant.
- **PM-only planning artifact.** This doc captures scope for the investigation; the investigation itself produces the findings/recommendation (and may become a code task or epic).

## Scope

**In scope (investigation only):**
- Read the `AshJsonApi.Router` / `AshJsonApi.OpenApi` source in `deps/ash_json_api` (1.6.5) to understand how `paths` are emitted from domains/resources.
- Inspect the actual spec JSON served at `/api/json/open_api` (start the server or call the endpoint) — confirm `paths` is empty and dump what `components` exist.
- Determine the root cause: router/domain config gap, resources missing JSON:API route/OpenAPI declarations, the `:api` pipeline (auth plugs) affecting the spec endpoint, or an `ash_json_api` version limitation.
- Compare against a known-working `AshJsonApi` OpenAPI setup (official docs/examples) for version 1.6.5.
- Write a findings section (below) with: confirmed root cause, minimal repro, recommended fix, and a go/no-go on expanding into an epic.

**Out of scope:**
- Implementing the actual fix (separate task/epic after findings).
- Regenerating types / retiring the bridge types (follow-up).
- CI wiring for `generate-types` (follow-up).

## Validation

- Findings captured in this doc's Completion section: root cause, repro, recommended fix, and the decision (quick fix vs epic).
- If the fix is a small config change (a few lines), optionally include a proof-of-concept diff; otherwise describe the required shape so the follow-up task(s) can be scoped confidently.

## References

- `apps/web/package.json:20` (generate-types target URL)
- `apps/platform/lib/flux_vale_web/ash_json_api_router.ex` (AshJsonApi.Router + open_api)
- `apps/platform/lib/flux_vale_web/router.ex:20-29` (/api/json scope, swaggerui forward)
- `deps/ash_json_api` (1.6.5) — Router & OpenApi modules
- Bridge types: `apps/web/src/api/catalog-types.ts`, `apps/web/src/api/pod-types.ts`, `apps/web/src/api/types.ts`
- Triggered by: `fluxvale-1pc.3` (Dynamic env var form)

## Completion

- **Status:** Planning
- **Claimed at:** —
