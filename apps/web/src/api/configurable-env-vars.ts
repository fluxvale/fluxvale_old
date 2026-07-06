/**
 * Contract for an AppVersion's `configurable_env_vars` schema.
 *
 * OpenAPI cannot describe this shape: AshJsonApi serializes the `:map`
 * attribute as a generic object, so the generated `types.ts` types it as
 * `Record<string, never>` (see types.ts). The keys are runtime app-specific
 * field names and the values are spec objects, so this contract is hand-
 * defined and MUST stay in sync with the backend loader
 * (`FluxVale.Seeds.CatalogData` / `validate_env_var_spec/1`) and the pod
 * validation (`ValidateEnvVarsAgainstSchema`).
 *
 * The zod schema is the single source of truth; the TS type is inferred from
 * it and parsed at the API boundary (`resolveAppVersions`) to catch drift.
 */
import { z } from "zod";

export const CONFIGURABLE_ENV_VAR_TYPES = ["string", "integer", "boolean"] as const;
export type ConfigurableEnvVarType = (typeof CONFIGURABLE_ENV_VAR_TYPES)[number];

export const configurableEnvVarSpecSchema = z.object({
  label: z.string(),
  description: z.string().optional(),
  type: z.enum(CONFIGURABLE_ENV_VAR_TYPES),
  required: z.boolean().optional(),
  // The backend serializes `default` as a native value matching the field's
  // type (e.g. 587 for :integer, true for :boolean) — see
  // app_version_api_test.exs. Coerce to string here since env_vars values are
  // always strings.
  default: z.union([z.string(), z.number(), z.boolean()]).transform(String).optional(),
  secret: z.boolean().optional(),
});

export type ConfigurableEnvVarSpec = z.infer<typeof configurableEnvVarSpecSchema>;

/**
 * Parses an AppVersion's raw `configurable_env_vars` attribute. Returns `{}`
 * on any shape mismatch so a malformed spec never crashes the catalog — the
 * form simply hides its schema-driven section when the map is empty.
 */
export function parseConfigurableEnvVars(raw: unknown): Record<string, ConfigurableEnvVarSpec> {
  const parsed = z.record(z.string(), configurableEnvVarSpecSchema).safeParse(raw);
  if (parsed.success) return parsed.data;

  // Drift between backend and this contract — surface it loudly but recover.
  console.warn("[configurable_env_vars] failed to parse spec; defaulting to {}", {
    error: parsed.error.message,
    raw,
  });
  return {};
}
