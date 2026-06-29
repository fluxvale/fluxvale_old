## Goal

Add a `configurable_env_vars` attribute to AppVersion (schema-based map), expose it via JSON:API, and define Kavita's SMTP settings in the catalog data.

## Context

Child 1 of the "Configurable app environment variables via schema" epic (fluxvale-1pc). This is the enabler — the frontend and pod validation both depend on this schema being available via the API.

## Schema Format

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

Supported types: `:string`, `:integer`, `:boolean`
Secret fields render as password inputs (frontend concern, child .3).

## Scope

**In scope:**
- New `configurable_env_vars` attribute on AppVersion (Ash `:map` type, `allow_nil?: true`, `public?: true`)
- Migration + snapshot
- Update `CatalogData` loader to parse the schema from YAML
- Update `catalog_data.yaml` with Kavita SMTP schema
- Update seed to load the schema
- Tests

**Out of scope:**
- Pod validation (child .2)
- Frontend form (child .3)

## Validation

- `AppVersion` exposes `configurable_env_vars` via JSON:API
- Catalog API response includes the schema for Kavita
- Tests verify the schema is loaded and parsed correctly

## References

- Parent epic: fluxvale-1pc
- AppVersion: apps/platform/lib/flux_vale/domains/catalog/resources/app_version.ex
- Catalog data: apps/platform/priv/repo/seeds/catalog_data.yaml
- Seeds: apps/platform/lib/flux_vale/seeds/catalog_data.ex

## Completion

- **Status:** Planning
- **Claimed at:** —
