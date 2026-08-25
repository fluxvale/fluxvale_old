# beads Task: 64o.6 — OpenAPI diff PR comment

## Goal

On PRs that change the platform API, automatically post a comment showing endpoint and schema deltas (breaking + additive) using `oasdiff`, so the reviewer can see the API contract impact at a glance without diffing controllers by hand.

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Near-zero maintenance — pure automation on top of the already-generated OpenAPI spec. The platform already emits OpenAPI (consumed by `apps/web` `npm run generate-types`); this just diffs it between the PR head and base.

## Decisions

- **Tool:** `oasdiff` (github/Tufin/oasdiff) — purpose-built for OpenAPI breaking-change detection. Alternative: redocly; oasdiff is leaner for this use case. Installed in CI via official GitHub Action (`oasdiff/oasdiff-action`) or Docker image.
- **Trigger:** PRs touching `apps/platform/**` (new workflow `openapi-diff.yml`, triggered on `pull_request` with `paths:` filter).
- **Comment format:** Sticky comment via `marocchino/sticky-pull-request-comment` (updates same comment per push — no spam). Sections: "No API changes" / "Breaking changes" / "Additive changes".
- **Blocking vs informational:** **Informational only** initially (comment, don't fail CI). Promote to required later if desired.
- **Baseline:** Diff PR-head OpenAPI against merge-base OpenAPI (generate both in the job). No persistent baseline store.

### Spec generation (investigation result 2026-06-22)
- The spec is rendered by `AshJsonApi.OpenApi.spec/2` (`deps/ash_json_api/lib/ash_json_api/json_schema/open_api.ex:73`), which introspects Ash resource definitions at compile time. **It does NOT need a running server or database** — only a compiled app.
- No static spec file exists today; the live endpoint is `/api/json/open_api` (served by `AshJsonApi.Controllers.OpenApi`).
- **Dump script:** A small `apps/platform/priv/scripts/dump_openapi.exs` run via `mix run`:
  ```elixir
  spec = AshJsonApi.OpenApi.spec(
    domains: [FluxVale.Infrastructure, FluxVale.Catalog],
    open_api_title: "FluxVale API"
  )
  IO.write(Jason.encode!(spec, pretty: true))
  ```
  This avoids needing Postgres in the diff job (unlike boot-and-curl).

### CI workflow structure
- **Single job**, two compile+dump cycles (head then merge-base), with Elixir build cache to keep the second compile fast:
  1. Checkout PR head → `mix deps.get` → `mix compile` → dump `head.json`.
  2. Checkout merge-base (`origin/main`) in a second dir → recompile → dump `base.json`.
  3. Run `oasdiff` (breaking) + `oasdiff changelog` (additive) between `base.json` and `head.json`.
  4. Format results into Markdown, post sticky comment.
- Only runs when `apps/platform/**` changes (paths filter).

## Scope Boundaries

- **In:** CI job that generates base+head OpenAPI, runs oasdiff, posts a PR comment.
- **Out:** Enforcing no-breaking-changes as a gate (informational comment only, initially). API smoke execution (`64o.5` covers that).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation)
- OpenAPI: platform-generated spec (see AGENTS.md type-gen workflow)
- Change detection: `.github/workflows/ci.yml` (dorny/paths-filter)
- oasdiff: https://github.com/Tufin/oasdiff

## Validation

- ✅ Dump script (`apps/platform/priv/scripts/dump_openapi.exs`) generates valid OpenAPI JSON (14 paths, ~180KB) via `mix run --no-start` — no DB needed.
- ✅ Workflow YAML validated.
- ⏳ End-to-end CI validation: the workflow runs on this PR (it touches `apps/platform/**`); verify the sticky comment appears with the correct diff output.
- ⏳ Verify: a PR with no API changes posts "✅ No API changes detected."

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-06-22
- **Implemented:** `apps/platform/priv/scripts/dump_openapi.exs` + `.github/workflows/openapi-diff.yml`
