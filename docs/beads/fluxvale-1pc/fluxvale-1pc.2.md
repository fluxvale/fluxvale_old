## Goal

When creating a pod with an AppVersion that has a `configurable_env_vars` schema, validate user-provided env vars against the schema (required fields, type checking) and merge with defaults.

## Context

Child 2 of the "Configurable app environment variables via schema" epic (fluxvale-1pc). Depends on child .1 (schema attribute on AppVersion), which is closed. Child .1 delivered the `configurable_env_vars` map attribute on `AppVersion` (`allow_nil?: false`, default `%{}`, public), exposed via JSON:API, validated by the `CatalogData` loader. The schema persists with **string keys and string `type` values** (jsonb round-trip — atoms do not survive serialization).

## Decisions

- **Architecture — split into two concerns (single AppVersion read each):**
  - **Extend `DeriveFromAppVersion`** to also merge `default_env_vars` from the AppVersion under the user-provided `env_vars` (user values override). It already loads the version for `image`/`port`, so this is a natural extension and avoids a second DB read for the merge.
  - **New validation `ValidateEnvVarsAgainstSchema`** loads the AppVersion for `configurable_env_vars` and validates the *already-merged* `env_vars`. Ash runs changes → validations, so order is correct (merge happens first).
  - The task text named a single "change module"; this split is cleaner (one concern per module) and matches the existing `DeriveFromAppVersion` + `EnvVarValues` separation.

- **Type-checking semantics — parseability, no coercion.** `EnvVarValues` (and K8s Secrets) require all env_vars values to be strings, so an `:integer` field arrives as e.g. `"3000"`. Validation checks the string is *parseable* as the declared type, and does **not** coerce/convert (values stay strings):
  - `:string` → always valid
  - `:integer` → `Integer.parse/1` succeeds with no leftover
  - `:boolean` → value is `"true"` or `"false"`

- **Required check against the merged map.** A schema field with `"required": true` must be present (non-empty) in the final merged env_vars (user + `default_env_vars`). The schema's per-field `default` is treated as a **frontend pre-fill hint** (child .3), not auto-applied by the backend — keeps a single merge source (`default_env_vars`) and avoids two overlapping default mechanisms.

- **"Required present" = non-empty value.** An empty string `""` counts as "missing" for required fields (matches the schema's `default: ""` convention for optional string fields — empty = unset).

- **Empty schema (`%{}`) is a no-op** for validation; `default_env_vars` still merge. This is the path Kavita takes today (no configurable vars).

- **Registration:** validation runs `on: :create` with `where: [present(:app_version_id)]` so manual/custom pods (no AppVersion) are unaffected.

- **String keys/types everywhere** — consistent with .1's decision. The validation reads `spec["type"]` (`"string"`/`"integer"`/`"boolean"`) and `spec["required"]` (boolean). No `String.to_atom/1`.

## Scope

**In scope:**
- `DeriveFromAppVersion` extended to merge `default_env_vars` under user env_vars
- New validation `ValidateEnvVarsAgainstSchema` (required + type parseability)
- Tests: missing required, wrong type, valid override, defaults applied, no schema

**Out of scope:**
- Frontend rendering (child .3)
- Runtime env var editing
- Catalog data seeding (deferred per .1)

## Validation

- Pod create with missing required env var → error naming the field
- Pod create with wrong-typed env var → error naming the field + type
- Pod create with valid user override → merged and stored (user wins over default)
- Pod create without user env vars → `default_env_vars` applied
- Pod create against an AppVersion with no schema (`%{}`) → no validation, defaults still merged

## References

- Parent epic: fluxvale-1pc
- Depends on: fluxvale-1pc.1 (closed, PR #231)
- Pod create action: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex
- DeriveFromAppVersion: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/derive_from_app_version.ex
- EnvVarValues validation (pattern reference): apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/env_var_values.ex
- AppVersion resource: apps/platform/lib/flux_vale/domains/catalog/resources/app_version.ex

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-01
- **Closed at:** 2026-07-02
- **Merged via:** PR #238

### Outcome

- `DeriveFromAppVersion` now merges `default_env_vars` under user-provided `env_vars` (user values win), in addition to deriving `image`/`port`.
- New validation `ValidateEnvVarsAgainstSchema` (`on: :create`, `where: [present(:app_version_id)]`) validates the merged env_vars against the AppVersion's `configurable_env_vars` schema: required-present (non-empty) + type parseability (`:string` / `:integer` / `:boolean`), with no coercion (values stay strings per `EnvVarValues`). Non-string values are deferred to `EnvVarValues` (no `Integer.parse` crash). Errors are `Ash.Error.Changes.InvalidAttribute` on `:env_vars`, naming the offending field.
- 11 new tests cover: default merge, user override, missing required, empty required, integer non-numeric, integer leftover chars, boolean non-true/false, valid typed vars, multiple accumulated errors, non-string crash-prevention, and no-schema pass-through.
- Gates: compile clean, credo clean, dialyzer 0 errors, 412 tests / 0 failures, coverage 94.81% (main 93.64%, +1.17%).
- No changelog entry (feature not user-visible until child .3 ships the frontend form).
