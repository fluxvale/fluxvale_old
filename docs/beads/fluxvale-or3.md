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

## Findings

### Root cause

**The generated `types.ts` is a stale scaffolding artifact — it has never been regenerated since AshJsonApi was configured with real domains.** It is not a spec-generation or parser problem.

Evidence chain (all verified):
1. **The runtime spec is complete.** `FluxValeWeb.AshJsonApiRouter.spec/0` returns a full OpenAPI 3 document: **14 paths** (`/app-versions`, `/pods`, `/pods/{id}/deploy`, …) plus schemas for `pod`, `cluster`, `app_version`, etc. `AshJsonApi.OpenApi` walks `domains → resources → routes` correctly (`json_schema/open_api.ex:1505-1536`).
2. **`openapi-typescript` parses it correctly.** Dumping the live spec to JSON and running `openapi-typescript 7.13.0` on the file produces a **2509-line** `types.ts` with full `paths`, `operations`, and `configurable_env_vars` referenced throughout (175 matches). No parser incompatibility.
3. **A failed live fetch fails loudly.** With the server down, `openapi-typescript http://localhost:4000/...` throws `ResolveError: fetch failed` (ECONNREFUSED), exits 1, and writes **no file**. So the empty `types.ts` was *not* caused by a fetch failure against a down server.
4. **The committed empty file matches an empty-domains spec** — only the base JSON:API `error`/`errors`/`link`/`links` schemas (emitted regardless of domains) survive, with `paths = Record<string, never>`.
5. **`git log` confirms staleness:** `apps/web/src/api/types.ts` was added in "Create Web App (#10)" and touched once in "#11" — never since AshJsonApi was wired up. The team built hand-maintained bridge types (`catalog-types.ts`, `pod-types.ts`) instead of regenerating.
6. The auth pipeline is **not** the cause: `Plugs.Authenticate` does not halt on missing auth — it assigns `current_user: nil`, so the spec endpoint is served fully to unauthenticated callers (which is how `generate-types` fetches it).

### Repro

```bash
# 1. Start the API
cd apps/platform && mix phx.server
# 2. Regenerate (currently produces a complete 2509-line file when the server is up)
cd ../web && npm run generate-types
```

### Recommended fix

**This is a small fix, NOT an epic.** The generator works; the artifact is just stale.

1. **Immediate (unblocks `fluxvale-1pc.3`):** run `npm run generate-types` against the running server → produces a complete `types.ts` with `configurable_env_vars`. Verify `npm run typecheck` + `npm run build`. The generated type can then be referenced (directly or via the existing bridge `catalog-types.ts`) for the env var form.
2. **Preventive (small follow-up, defer or skip):** add a guard so `types.ts` can't silently go stale again — either a CI check that regenerates and diffs, or a prominent note in the web workflow doc. Note: there is **no** `generate-types:static` script (AGENTS.md references one that doesn't exist) and no committed spec file.
3. **Optional larger effort (separate issue):** migrate frontend consumers off the hand-maintained bridge types onto generated types. This touches many files and is independent of the immediate fix — file as its own issue if desired.

### Go/no-go on epic

**No epic.** The fix is "regenerate + verify" — a single small task. The epic proposal is withdrawn; `fluxvale-1pc.3` can proceed using the regenerated type (or, if preferred, the original hand-maintained workaround for `.3` while regeneration is a fast-follow).

## Completion

- **Status:** Closed (investigation complete)
- **Claimed at:** 2026-07-03
- **Outcome:** Root-caused to a stale `types.ts` scaffolding artifact; spec generation and parser are both healthy. Fix is a simple regeneration — no epic needed. Recommendation: regenerate now to unblock `fluxvale-1pc.3`; defer a CI staleness guard and bridge-type migration as separate optional issues.
