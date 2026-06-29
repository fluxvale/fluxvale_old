# beads Epic: 1pc — Configurable app environment variables via schema

## Goal

Allow catalog apps to declare a schema of user-configurable environment variables (with types, descriptions, required flags, secret handling), render them dynamically in the create pod form, and validate them on pod creation.

## Context

During browser E2E testing, we discovered that Kavita requires SMTP settings to send email validation links. Without configurable env vars, users create pods that can't send emails. The current `default_env_vars` on AppVersion are fixed defaults with no user override mechanism.

## Schema Format

Each AppVersion can declare a `configurable_env_vars` schema:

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
Secret fields render as password inputs.

## Decisions

- **Schema stored on AppVersion** (not App) — different versions may support different config options
- **Schema is a plain map** (Ash `:map` type) — no custom Ecto type needed
- **Validation is a change module** — runs during Pod create, same pattern as `DeriveFromAppVersion`
- **Secrets stored in K8s Secrets** — same mechanism as current `env_vars`, no encryption change
- **Frontend fetches schema via JSON:API** — the `configurable_env_vars` field is `public?: true` on AppVersion

## Sub-task Breakdown

| Issue | Task | Priority | App | Depends on |
|------|------|----------|-----|------------|
| fluxvale-1pc.1 | Env var schema on AppVersion + JSON:API + catalog data | P1 | platform | — |
| fluxvale-1pc.2 | Pod create validation against schema | P1 | platform | .1 |
| fluxvale-1pc.3 | Dynamic env var form in CreatePodForm | P1 | web | .1 |

### Dependency Graph

```
  .1 (schema + catalog)
     ├──→ .2 (pod validation)
     └──→ .3 (frontend form)
```

## Scope

**In scope:**
- New `configurable_env_vars` attribute on AppVersion (map type)
- JSON:API exposure of the schema field
- Pod create merges user env vars with defaults, validates required fields
- Frontend renders dynamic env var section based on selected AppVersion
- Catalog data for Kavita SMTP settings

**Out of scope:**
- Runtime env var editing (post-deploy) — separate task
- Secret encryption (env vars stored in K8s Secrets, same as now)
- Per-user secret management / vault integration

## References

- AppVersion: apps/platform/lib/flux_vale/domains/catalog/resources/app_version.ex
- Pod create: apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex
- CreatePodForm: apps/web/src/features/pods/components/CreatePodForm.tsx
- Catalog data: apps/platform/priv/repo/seeds/catalog_data.yaml

## Validation

The epic is complete when:
- [ ] AppVersion exposes `configurable_env_vars` via JSON:API
- [ ] Kavita AppVersion has SMTP settings schema
- [ ] Pod create validates required env vars against schema
- [ ] Create pod form renders env var fields dynamically
- [ ] Secret fields render as password inputs
- [ ] A pod created with SMTP settings sends emails

## Completion

- **Status:** Planning
- **Started at:** 2026-06-29
- **Sub-tasks:** 0/3 complete
