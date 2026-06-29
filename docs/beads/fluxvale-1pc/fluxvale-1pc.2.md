## Goal

When creating a pod with an AppVersion that has a `configurable_env_vars` schema, validate user-provided env vars against the schema (required fields, type checking) and merge with defaults.

## Context

Child 2 of the "Configurable app environment variables via schema" epic (fluxvale-1pc). Depends on child .1 (schema attribute on AppVersion).

## Scope

**In scope:**
- New change module `ValidateEnvVarsAgainstSchema` that runs during Pod create
- Reads `configurable_env_vars` from the AppVersion
- Validates required fields are provided in the pod's `env_vars`
- Type-checks values (integer fields get integers, etc.)
- Merges user values with `default_env_vars` (user values override)
- Tests for validation: missing required, wrong type, valid override

**Out of scope:**
- Frontend rendering (child .3)
- Runtime env var editing

## Validation

- Pod create with missing required env var → error with field name
- Pod create with valid env vars → merged and stored
- Pod create without any user env vars → defaults applied

## References

- Parent epic: fluxvale-1pc
- Depends on: fluxvale-1pc.1
- Pod create action: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex
- DeriveFromAppVersion: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/derive_from_app_version.ex

## Completion

- **Status:** Planning
- **Claimed at:** —
