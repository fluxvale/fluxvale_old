# beads Task: 435 — Catalog Domain

## Goal

Create an Ash `Catalog` domain with resources for browsing deployable applications, so users can one-click deploy an app from the catalog instead of supplying a raw container image — completing the core MVP flow (browse → deploy → running instance).

## Context

This is the keystone backend task for the app-catalog MVP. It unblocks:

- `fluxvale-5qa` — App Catalog Frontend (grid/list view, search, filter, one-click deploy)
- `fluxvale-br3` — Seed App: Forgejo (the first dogfooded catalog entry)

**Current state:** The only deployable primitive is `FluxVale.Infrastructure.Pod` (`apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`), where the user supplies a free-form `image`, `port`, `env_vars`, and resource limits. There is no concept of a curated catalog, templates, or versions.

**Existing conventions to follow:**
- Domains: `FluxVale.Identity` (plain `Ash.Domain`) and `FluxVale.Infrastructure` (`Ash.Domain` + `AshJsonApi.Domain`, `authorize? true`).
- Resources use `AshPostgres.DataLayer`, `AshJsonApi.Resource`, `Ash.Policy.Authorizer` (see `Pod` as the reference resource).
- JSON:API `type` + `base` route pattern (`/pods`, etc.).

The catalog domain should mirror the `Infrastructure` domain (JSON:API enabled, authorized) since the frontend will consume it.

## Proposed Data Model

```
Category  1──*  App  1──*  AppVersion
                                  │
                                  │ seeds (image/port/env/resources)
                                  ▼
                                Pod  (existing)
```

- **Category** — top-level grouping (e.g. "Databases", "Developer Tools", "Web Apps").
  Fields: `name`, `slug` (unique), `description`, `icon`.
  Has many Apps.

- **App** — the canonical catalog entry the user browses (e.g. "Forgejo").
  Fields: `name`, `slug` (unique), `tagline`, `description` (markdown), `icon`/`logo_url`, `source_url`, `docs_url`, `category_id`.
  Belongs to Category; has many AppVersions.

- **AppVersion** — a concrete deployable version (e.g. Forgejo 1.21.4).
  Fields: `app_id`, `version` (string), `image` (container image:tag), `port`, `default_env_vars` (map), `default_cpu_cores`, `default_memory_mb`, `default_storage_gb`, `release_notes`, `published_at`.
  Belongs to App. This is what a one-click deploy reads to seed a `Pod`.

- **Pod link (recommended):** add an optional `belongs_to :app_version` to the existing `Pod` resource so a running instance remembers which catalog app/version it was deployed from. Keeps the catalog read-only for MVP; deploys still create Pods.

## Decisions

- **New `Catalog` domain** at `lib/flux_vale/domains/catalog.ex`, JSON:API enabled + authorized, mirroring `Infrastructure`.
- **MVP scope = read-only catalog + seed data.** No admin CRUD UI; catalog is populated by a seed script (Forgejo first, tying into `br3`). Resources expose `index`/`get` JSON:API routes only initially.
- **One-click deploy does NOT live here.** This task delivers the catalog data model + endpoints + seed. The actual "create a Pod from an AppVersion" action is wiring consumed by `5qa` (frontend) — but we add the `Pod.app_version` relationship here so the contract is ready.
- **Slug-based lookups** for Categories and Apps (consistent with `Pod.slug`).

### Resolved: three entities, no AppTemplate

The issue title listed four entities (App, AppVersion, AppTemplate, Category), but `App` and `AppTemplate` overlap: in FluxVale's image-based `Pod` model, a deployable is just a concrete `image:tag` + fixed defaults — there is no separate parameterized/template layer for `AppVersion` to specialize. The version *is* the blueprint. So `AppTemplate` is dropped.

**Final model: Category → App → AppVersion** (no AppTemplate). If parameterized/charts-based deploys are wanted later, a template layer can be introduced then.

## References

- Existing deploy primitive: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- Domain patterns: `lib/flux_vale/domains/identity.ex`, `lib/flux_vale/domains/infrastructure.ex`
- Unblocks: `fluxvale-5qa` (catalog frontend), `fluxvale-br3` (seed app — first app TBD)
- Platform guidelines: `apps/platform/AGENTS.md`

## Validation

- `mix test` — 359 tests, 0 failures (catalog + existing suite). New tests: `category_test.exs`, `app_test.exs`, `app_version_test.exs`.
- `mix precommit` (compile --warnings-as-errors, deps.unlock --unused, format, credo, dialyzer, test) — **passes**.
- `mix coveralls` — 93.93% total (identical to main; no coverable lines added); catalog resource files report 0% consistent with all other pure-DSL Ash resources in the repo (Identity, Infrastructure domains and enum modules report identically).
- Catalog JSON:API endpoints registered under `/api/json/` via `AshJsonApiRouter` (Category → `/categories`, App → `/apps`, AppVersion → `/app-versions`).
- Migration reviewed: `20260621001515_add_catalog_domain.exs` only touches `categories`, `apps`, `app_versions`, and adds `pods.app_version_id` FK — no unrelated changes.

### Deferred to seed task (`fluxvale-br3`)
- No specific app is seeded in this PR. The first seed app (and whether Forgejo is the right starting point) is decided in `br3`.

### Deferred to frontend task (`fluxvale-5qa`)
- `npm run generate-types` (needs Phoenix running) to emit catalog TypeScript types.
- "Create a Pod from an AppVersion" wiring (reads AppVersion defaults, creates Pod with `app_version_id`).

## Completion

- **Status:** In Progress (implementation complete; pending review)
- **Claimed at:** 2026-06-21
- **Closed at:** _(pending)_
- **Merged via:** _(pending)_
- **Outcome:** Added `FluxVale.Catalog` domain (Category, App, AppVersion Ash resources), wired into config + JSON:API router, linked `Pod → AppVersion` (optional), generated + reviewed migration/snapshots, and added resource tests. Catalog data model only — no seed data (deferred to `br3`). All gates pass.
