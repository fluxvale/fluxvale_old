# beads Task: 1pc.1 — Env var schema on AppVersion + JSON:API + loader

## Goal

Add a `configurable_env_vars` schema attribute to `AppVersion`, expose it through JSON:API, and make the catalog YAML loader able to parse it (atom-keyed, typed). This delivers the schema *mechanism* that child tasks `.2` (pod validation) and `.3` (frontend form) depend on. No catalog data is seeded in this task.

## Context

Child 1 of the "Configurable app environment variables via schema" epic (`fluxvale-1pc`). The epic's original motivation was Kavita SMTP for email validation links, but research during planning showed **Kavita core does not read SMTP (or other rich config) from env vars** — only `PORT` (already modeled) and `TZ`. SMTP in Kavita is configured in-app (DB); SMTP-via-env-var exists only in the separate `kavitaemail` sidecar image.

Accordingly, this task is **mechanism-only (option B)**: build the schema attribute, loader, and JSON:API exposure, and verify with constructed/fixture schemas. Seeding real per-app config data is deferred to whenever each app is added to the catalog (catalog maintenance), since the catalog currently has only Kavita and Kavita has nothing meaningful to expose.

- Backend-only (`apps/platform`). No frontend, no infra, no live server execution.
- **Decoupled note:** the email-validation use case is no longer the driver for `.1`. A separate exploration (kavitaemail sidecar vs. in-app config) can be filed as its own issue if desired — out of scope here.

## Schema Format

The target shape the attribute/loader must support (exercised via test fixtures, not catalog data):

```elixir
%{
  "SMTP_HOST" => %{
    label: "SMTP Server Host",
    description: "Hostname of your SMTP server for sending emails",
    type: :string,
    required: false,
    default: "",
    secret: false
  },
  "SMTP_PASSWORD" => %{
    label: "SMTP Password",
    description: "Password for SMTP authentication",
    type: :string,
    required: false,
    secret: true
  }
}
```

Supported `type` values: `:string`, `:integer`, `:boolean`. `secret: true` fields render as password inputs (frontend concern, child `.3`).

## Decisions

- **Mechanism-only (option B):** no `catalog_data.yaml` change. Kavita gets no `configurable_env_vars` (it has no real env-var config to expose). The attribute/loader/JSON:API are built and tested with constructed + fixture schemas so all three types are covered.
- **Attribute placement:** `configurable_env_vars` on `AppVersion` (not `App`) — different versions may support different config options. Matches epic decision.
- **`allow_nil?: false` with `default %{}`** (deviates from the issue text, which said `allow_nil?: true`). Rationale: consistency with the existing `default_env_vars` attribute, a NOT NULL DB column, and nil-safety downstream — validation (`.2`) and the frontend (`.3`) can always iterate the map without a nil guard. An empty map means "no configurable vars." Confirmed by the engineer.
- **Plain Ash `:map` type** — no custom Ecto type. Shape is enforced by the loader, not the DB.
- **Loader keeps strings (implementation-time discovery):** the attribute is persisted as Postgres `jsonb`, so it round-trips with **string keys and string `type` values** — atoms do not survive serialization. Originally planned to normalize field keys/types to atoms, but that creates a confusing mismatch (loader yields atoms; DB/JSON:API yield strings). The loader now **validates only** (rejects unknown field names / unsupported types, defaults to `%{}`) and keeps everything as strings, matching exactly what the DB returns and JSON:API emits. No `String.to_atom/1` anywhere. This is what `.2` (validation reads from DB) and `.3` (frontend reads JSON) will consume.
- **Testability seam:** added `CatalogData.entries/1` (takes a path) alongside `entries/0` so the schema parsing can be exercised against a fixture YAML without touching the real seed data.
- **Defaults to `%{}` when omitted** from the YAML — same pattern as `default_env_vars` (this is the path Kavita now takes).
- **Action arguments:** add `:configurable_env_vars` to both the `create` and `update` default arg lists so JSON:API and seeds can write it. (Note: AGENTS.md's `public?: true` gotcha applies to action *arguments*, not attributes; the attribute's own `public? true` handles JSON:API exposure.)
- **Seed plumbing unchanged:** `seeds.ex` passes version attrs through generically; once the attribute is in the action list and `CatalogData` normalizes it, the seed converges idempotently. No edit to `seeds.ex`.
- **Migration review:** `mix ash.codegen configurable_env_vars` then read the generated migration end-to-end per AGENTS.md (watch for unrelated-table alterations), and commit migration + snapshot together.
- **JSON:API:** `public? true` on the attribute auto-exposes it in `app_version` responses and makes it writable via the existing `get`/`index` routes. No route or `includes` changes.

## Implementation Outline

1. `app_version.ex` — add `configurable_env_vars` attribute (`:map`, `allow_nil?: false`, `default %{}`, `public? true`); add `:configurable_env_vars` to create + update default arg lists.
2. `mix ash.codegen configurable_env_vars` — generate migration; strip the unrelated pods alters (derived-field drift) per AGENTS.md; delete the regenerated pods snapshot; commit the app_versions migration + snapshot.
3. `catalog_data.ex` — `normalize_version/1` reads `configurable_env_vars`; new `validate_env_var_spec/1` validates known field names + supported types (raises on unknown), keeps strings; defaults `%{}`. Added `entries/1` path overload for testability.
4. Tests — `catalog_data_test.exs` (loader parsing, all three types, raise-on-unknown, default `%{}`), `app_version_api_test.exs` (JSON:API exposure), `app_version_test.exs` (default `%{}` + round-trip storage).

## Scope

**In scope:** attribute + migration/snapshot, `CatalogData` loader, tests.

**Out of scope:** any `catalog_data.yaml` change, pod create validation (`.2`), frontend form (`.3`), runtime env var editing, secret encryption changes, the kavitaemail sidecar/email exploration.

## References

- Parent epic: `fluxvale-1pc`
- AppVersion: `apps/platform/lib/flux_vale/domains/catalog/resources/app_version.ex`
- Catalog data YAML: `apps/platform/priv/repo/seeds/catalog_data.yaml` (unchanged by this task)
- CatalogData loader: `apps/platform/lib/flux_vale/seeds/catalog_data.ex`
- Seeds: `apps/platform/lib/flux_vale/seeds.ex`
- AGENTS.md: ash.codegen review + JSON:API `public?` pitfalls
- Planning context: Kavita env vars are effectively just `PORT`/`TZ`; SMTP is in-app (DB), not env-var driven.

## Validation

- `mix ash.codegen configurable_env_vars` produced a migration; the auto-generated `alter table(:pods)` (which would wrongly nullable the derived fields `cluster_id/port/image`) was stripped per AGENTS.md "Intentional Snapshot Omission", and the regenerated pods snapshot deleted. Final migration only adds `configurable_env_vars` (`:map`, NOT NULL, default `'{}'`) to `app_versions`.
- `AppVersion` JSON:API `GET /api/json/app-versions/:id` + `index` include `configurable_env_vars` in attributes (string keys/types); empty object when unset — covered by `app_version_api_test.exs`.
- `CatalogData` loader: fixture YAML with `string`/`integer`/`boolean` entries parses to string-keyed maps with string `type` values; unknown type/field raises; omitted field yields `%{}` — covered by `catalog_data_test.exs`.
- `mix precommit` green: credo clean, dialyzer passed, 399 tests / 0 failures (20 k8s_integration excluded).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-29
- **Closed at:** 2026-06-29
- **Merged via:** PR #231
- **Outcome:** Delivered the configurable-env-vars *mechanism* — a `configurable_env_vars` map attribute on `AppVersion` (`allow_nil?: false`, default `%{}`, public), exposed via JSON:API, with a `CatalogData` loader that validates the schema (string keys/types matching the jsonb round-trip; descriptive raises for unknown fields/types/malformed shapes). No catalog data seeded (Kavita reads SMTP in-app), per the option-B decision. Coverage 94.5% (+0.86%); unblocks `.2` (pod validation) and `.3` (frontend form).
