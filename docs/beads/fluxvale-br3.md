# beads Task: br3 — Catalog App: Kavita

## Goal

Seed Kavita (self-hosted ebook / manga / comics server) as the **first entry** in the FluxVale app catalog, validating the catalog-seeding pattern end-to-end and giving the platform its first real, deployable app for users to browse and one-click deploy.

## Context

This task consumes the `Catalog` domain delivered in `fluxvale-435` (Category → App → AppVersion data model, JSON:API endpoints, Pod ↔ AppVersion link). `435` deliberately deferred seed data to `br3`.

**Original plan was Forgejo** — repurposed to **Kavita** after the engineer decided:
1. They prefer GitHub for code hosting (no need to dogfood Forgejo).
2. Kavita is a self-hosted app they actually want to use (real ebook/comics library).
3. As a catalog app, Kavita has broad appeal to self-hosters (unlike a feature-flag tool, which is too niche for a flagship seed).

**Why Kavita specifically:**
- Single .NET container with SQLite backend → simple, realistic deploy (not trivial, not over-engineered).
- Built-in OIDC support → future SSO integration with the existing Authentik instance.
- Active project, popular in the self-hosted community → recognizable catalog entry.

**Naming convention:** This is a **catalog app**, not a "seed app". Catalog entries are added via seeds (a business decision by the FluxVale team), never by end-users via UI. The seed is the *mechanism*; the catalog is the *surface*.

### Scope: single task, not an epic

All deliverables are tightly coupled (seed data + seed test) and ship in one PR. Touches only `apps/platform/`. No K8s template changes — the templates in `infra/kubernetes/templates/` are generic and parameterized by the Deployer from `AppVersion` defaults.

## Decisions

### Category: new `media` category

- **Slug:** `media`
- **Name:** "Media & Entertainment"
- **Rationale:** Broad enough to host future catalog entries (Jellyfin, Plex, Audiobookshelf, Komga, Stump). Kavita is its first entry. The category did not previously exist in seeds — created here.

### Kavita App record

- **slug:** `kavita`
- **name:** "Kavita"
- **tagline:** "Self-hosted digital library for ebooks, manga, and comics"
- **description:** Short markdown describing Kavita's purpose and audience.
- **icon_url:** Point to upstream logo URL (Kavita repo's `Logo/kavita.svg` via `raw.githubusercontent.com`). Can be self-hosted later if desired.
- **source_url:** `https://github.com/Kareadita/Kavita`
- **docs_url:** `https://wiki.kavitareader.com`

### Kavita AppVersion record

- **version:** `0.9.0.2` (current stable, released as a security hotfix on top of 0.9.x — verified via GitHub releases API on 2026-06-21)
- **image:** `kareadita/kavita:0.9.0.2`
  - **Pinned tag**, not `:latest`, for reproducibility. Future versions ship as new AppVersion rows.
- **port:** `5000` (Kavita's internal HTTP port)
- **default_env_vars:** `%{}` — Kavita is configured via its web UI / config file, no required env vars at first boot.
- **default_cpu_cores:** `0.5` — covers library scan bursts without over-provisioning.
- **default_memory_mb:** `512` — Kavita's recommended minimum.
- **default_storage_gb:** `5` — config DB + thumbnail cache. The library itself is mounted post-deploy via FluxVale's volume management (out of scope for the catalog entry).
- **release_notes:** One-line summary pointing at the upstream changelog.
- **published_at:** Set to `DateTime.utc_now()` at seed time on first creation only; preserved across re-runs (idempotent).

### Seed pattern: get-or-create (matches existing `seeds.exs`)

The existing seed for `Cluster.get_by_slug("local-dev")` uses **get-or-create** instead of `Ash.Seed.seed!/2` with `upsert_identity`. The comment in `seeds.exs` explains why: Ash validates ALL identities before reaching the DB upsert, so the unique-constraint fails even when `upsert_identity` is set. We follow the same pattern for Category, App, and AppVersion.

- All seed calls use `authorize?: false` (no user session during seeding).
- Re-running `mix run priv/repo/seeds.exs` must be idempotent — no duplicate rows, no error on existing data.

### Production entry point: `FluxVale.Release.seed/0`

Mirrors the existing `migrate/0` and `rollback/2` functions in `FluxVale.Release`. Used via `bin/flux_vale eval "FluxVale.Release.seed()"` in production releases (where Mix is unavailable).

- Loads the app, opens a repo context via `Ecto.Migrator.with_repo/2`, then calls `FluxVale.Seeds.run/0` directly inside that context so Ash writes land in the right DB.
- The `FluxVale.Seeds` module lives at `priv/repo/seeds.ex` (alongside `migrations/`), and `priv/repo` is included in `elixirc_paths` for all envs so the module compiles in production releases.
- `seeds.exs` remains as the dev-only entry point (`mix run priv/repo/seeds.exs`); it just calls `FluxVale.Seeds.run/0`.

### Tests: add a dedicated catalog-seed test file

No seed tests exist yet (only resource tests in `test/flux_vale/domains/catalog/`). Create `test/flux_vale/catalog_seed_test.exs` covering:

1. **Idempotency** — running the seed section twice produces the same single Category/App/AppVersion (no duplicates).
2. **Correctness** — Kavita App exists with slug `kavita`, linked to the `media` category.
3. **Version linkage** — the AppVersion is linked to the App, with the expected image and port.

Use `FluxVale.DataCase` (matches the catalog resource tests). The test will invoke the seed logic directly (extract seed helpers into a `FluxVale.Seeds` module so they're callable from both `seeds.exs` and tests, mirroring how other Ash projects structure this).

### Out of scope (deferred or non-FluxVale)

- **OIDC integration with Authentik** — **not a FluxVale task at all.** Kavita configures OIDC providers via its own admin UI post-deploy (verified in `Kavita.Services/OidcService.cs` and the auth docs). The FluxVale deploy just needs to expose Kavita at a reachable URL; the rest is admin config inside Kavita (enter Authentik client ID/secret/discovery URL, set role sync, done). No deploy-time env vars or secrets required from FluxVale.
- **Multiple AppVersions** — only the current stable version is seeded. Backfill or rolling-version strategy is a later concern.
- **Frontend catalog UI** — tracked separately in another epic (`fluxvale-5qa` and friends).
- **Icon self-hosting** — upstream URL is fine for MVP.
- **Library volume mount UX** — depends on FluxVale's volume management feature.

### Deploy-time concerns (note, not scope)

- Kavita's `TokenKey` (JWT signing key) auto-generates on first run into `appsettings.json` inside the container's config volume. As long as the PVC from `infra/kubernetes/templates/pvc.yaml` persists, this works transparently. PVC loss = forced re-login, which is Kavita's standard behavior.
- Kavita behind FluxVale's Traefik ingress may need `BaseUrl` set in `appsettings.json` post-deploy for OIDC redirects to work — that's an admin task inside Kavita, not a FluxVale deploy concern.

### Live server execution

⚠️ **None required.** This is seed data + tests, all local. The seeds run against the local dev DB. No `kubectl`, `helm`, `tofu apply`, or remote SSH. (Future tasks that actually deploy Kavita to a real cluster will trigger the live-server-execution rule.)

## References

- **Kavita repo:** https://github.com/Kareadita/Kavita
- **Kavita wiki:** https://wiki.kavitareader.com
- **Catalog domain (delivered by `fluxvale-435`):**
  - `apps/platform/lib/flux_vale/domains/catalog.ex`
  - `apps/platform/lib/flux_vale/domains/catalog/resources/app.ex`
  - `apps/platform/lib/flux_vale/domains/catalog/resources/app_version.ex`
  - `apps/platform/lib/flux_vale/domains/catalog/resources/category.ex`
- **Existing seeds:** `apps/platform/priv/repo/seeds.exs` (only seeds `local-dev` Cluster today)
- **Catalog resource tests (pattern reference):** `apps/platform/test/flux_vale/domains/catalog/`
- **K8s templates (no changes needed):** `infra/kubernetes/templates/{deployment,ingress,pvc,secret,service}.yaml`
- **Parent design doc:** `docs/beads/fluxvale-435.md` (Catalog Domain — Closed)

## Validation

- `mix compile --warnings-as-errors` — passes.
- `mix format --check-formatted` — passes (formatter required leading-string pipe style for `App.get_by_slug!` chains; applied).
- `mix credo --strict` — 0 issues (consistency warnings about `{:error, _}` named as `_not_found` to match codebase convention).
- `mix test` — 365 tests, 0 failures (20 k8s_integration excluded). New file `test/flux_vale/catalog_seed_test.exs` adds 6 tests covering correctness, idempotency, and `run/0`.
- `mix dialyzer` — 0 errors.
- Manual JSON:API check deferred (requires running Phoenix + DB cycle); tests already exercise the seed helpers end-to-end against the sandboxed DB.

### Implementation notes (captured during build)

- **Test DB state gotcha:** the idempotency test initially failed because the shared test DB had a pre-existing `developer-tools` Category from prior worktree sessions. Fixed by making the idempotency assertions query-by-slug (not count-all) so they remain valid as the catalog grows and as the shared test DB accumulates state from other suites. The seed itself was always correctly idempotent — `Category.get_by_slug("media")` returned the existing record on the second run, as expected.
- **`published_at` precision:** Ash stores `utc_datetime_usec` with microsecond precision; test assertion uses `~U[2026-05-14 14:04:05.000000Z]` to match.
- **Ash filter expression syntax:** `import Ash.Query` inside the function is required so `filter(app_id == ^x and version == ^y)` parses field references as Ash expressions rather than Elixir variables. Matches the pattern in `pod/generate_slug_and_subdomain.ex:117-127`.
- **Pin vs latest tag:** pinned to `0.9.0.2` (current stable as of 2026-06-21, includes CVE-2026-47202 fix). The Kavita release also loosened OIDC URL validation, which will make the future Authentik integration smoother.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-21
- **Closed at:** 2026-06-21
- **Merged via:** PR #186
- **Outcome:** Seeded Kavita v0.9.0.2 as the first FluxVale catalog app under a new `media` category. Catalog seed data lives in a declarative YAML file (`priv/repo/seeds/catalog_data.yaml`); seed logic in `FluxVale.Seeds` (`lib/flux_vale/seeds.ex`) reads the YAML via `FluxVale.Seeds.CatalogData` and performs idempotent get-or-create for each record. Added `FluxVale.Release.seed/0` as the production entry point (mirrors `migrate/0`), wired into the K8s deployment as a post-migration initContainer so seeds run automatically on every deploy. 7 tests covering correctness, idempotency, and create-when-missing paths. All gates green on CI.
