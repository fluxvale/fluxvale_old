## Goal

Render a dynamic env var configuration section in `CreatePodForm` based on the selected AppVersion's `configurable_env_vars` schema.

## Context

Child 3 (final) of the "Configurable app environment variables via schema" epic (`fluxvale-1pc`). Depends on `.1` (schema on AppVersion + JSON:API) and `.2` (server-side validation, merged). Now also unblocked by `fluxvale-bs3` (regenerated `types.ts`).

## Decisions

- **The generated `types.ts` cannot drive this field.** Verified post-`bs3`: AshJsonApi serializes the `:map` attribute as a generic object, so `types.ts` types `configurable_env_vars` (and `default_env_vars`) as `Record<string, never>`. OpenAPI cannot express a map of runtime-varying keys → a spec object. So a hand-defined contract is the *only* option for the value shape — this is correct, not a workaround.

- **Hand-defined contract type + zod schema** (`src/api/configurable-env-vars.ts`):
  - `ConfigurableEnvVarType = "string" | "integer" | "boolean"`
  - `ConfigurableEnvVarSpec { label; description?; type; required?; default?; secret? }`
  - `configurableEnvVarSpecSchema` (zod) — single source of truth; the TS type is `z.infer` of it.

- **Bridge type extended, correctly.** Add `configurable_env_vars: Record<string, ConfigurableEnvVarSpec>` to `AppVersionAttributes` (parallel to the existing `default_env_vars`). Bridge types model the flattened app-level shape (post-`fromJsonApi`); generated types model the raw envelope. Different roles.

- **Runtime guard at the API boundary (the genuinely-correct investment).** Parse each app_version's `configurable_env_vars` through the zod schema in `resolveAppVersions` (`hooks.ts:228`). Use `safeParse`; on failure, log + default to `{}` (don't crash the whole catalog list over one malformed spec — the form hides its section when the map is empty). This catches backend/frontend drift loudly at runtime, compensating for the dynamic-map shape that static types can't enforce.

- **Form integration.** Single `env_vars` field stays the source of truth. The Controller render splits it into schema-keys vs extra-keys:
  - When the selected AppVersion has a schema → render `ConfigurableEnvVars` (schema keys) **and** keep `PodEnvVarEditor` for arbitrary extras (fed `env_vars` minus schema keys, so fields aren't editable twice).
  - When no schema → current behavior (free-form editor only).
  - Prefill: schema fields initialize from each spec's `default` (the frontend hint per `.2`'s decision); merged over `default_env_vars`.
  - A `hasSchemaError` state feeds `submitDisabled` (required-empty blocks submit, mirroring `.2`'s `"" = missing` semantic).

## Scope

**In scope:**
- `configurable-env-vars.ts` — contract type + zod schema.
- `catalog-types.ts` — add `configurable_env_vars` to `AppVersionAttributes`.
- `hooks.ts` — zod `safeParse` guard in `resolveAppVersions`.
- `ConfigurableEnvVars.tsx` — schema-driven section (`:string`→text/`secret`→password, `:integer`→number, `:boolean`→Switch storing `"true"`/`"false"`).
- `CreatePodForm.tsx` — integrate the section; split env_vars in the Controller.
- Tests: zod schema, boundary guard, component, form integration.

**Out of scope:**
- Runtime env var editing (post-deploy).
- Full migration of all frontend consumers off bridge types (separate issue).
- Backend changes (`.1`/`.2` done).

## Validation

- `configurable-env-vars.ts` schema: parses valid specs; rejects unknown types / malformed shapes.
- Boundary guard: malformed `configurable_env_vars` → falls back to `{}` (catalog still loads).
- Component: renders string/integer/boolean; secret→password; required-empty sets error; boolean toggles store `"true"`/`"false"`.
- Form: schema section appears when AppVersion has a schema; hidden otherwise; required schema field blocks submit; schema values included in the POST payload.
- `npm run ci` green; coverage ≥ main.

## References

- Parent epic: `fluxvale-1pc`; depends on `.1`, `.2` (done); unblocked by `fluxvale-bs3`.
- `CreatePodForm`: `apps/web/src/features/pods/components/CreatePodForm.tsx`
- `PodEnvVarEditor` (extras pattern): `apps/web/src/features/pods/components/PodEnvVarEditor.tsx`
- Boundary: `resolveAppVersions` in `apps/web/src/api/hooks.ts:228`
- Generated-types limitation: `apps/web/src/api/types.ts:1784` (`configurable_env_vars: Record<string, never>`)
- Backend validation (`.2`): `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/validate_env_vars_against_schema.ex`

## Completion

- **Status:** Implemented
- **Claimed at:** 2026-07-03

### Outcome
- New `src/api/configurable-env-vars.ts`: hand-defined `ConfigurableEnvVarSpec` contract + zod schema (single source of truth; TS type inferred). `parseConfigurableEnvVars` safe-parses at the API boundary, falling back to `{}` + `console.warn` on drift.
- `catalog-types.ts`: added `configurable_env_vars` to `AppVersionAttributes`.
- `hooks.ts`: `resolveAppVersions` now runs each app_version's `configurable_env_vars` through the zod guard (validated contract at the system edge — compensates for OpenAPI typing the field as `Record<string, never>`).
- New `ConfigurableEnvVars.tsx`: schema-driven section (`:string`→text/`secret`→password, `:integer`→number, `:boolean`→Switch storing `"true"`/`"false"`); required-empty reports via `onErrorChange`.
- `CreatePodForm.tsx`: schema-aware env-vars Controller — renders `ConfigurableEnvVars` for schema keys + keeps `PodEnvVarEditor` for extras (schema keys excluded); prefill seeds schema fields from each spec's `default`; `hasSchemaError` gates submit.
- Tests: 24 new (zod contract ×11 incl. native-default coercion, component ×9, form integration ×4 incl. required-blocks-submit, schema-in-payload, extras-coexist, schema→no-schema reset). Gates: web ci green, 487 tests, Web 95.49% (+5.94%), patch clean.
- Closes epic `fluxvale-1pc`.
- **Follow-up filed:** `fluxvale-5tg` (P2) — surface silent value loss when a free-form extra key collides with a schema field key.
