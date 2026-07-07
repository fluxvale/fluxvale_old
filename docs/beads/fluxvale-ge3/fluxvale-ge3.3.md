# beads Task: ge3.3 — Add username to User

## Goal
Add a unique `username` attribute to `FluxVale.Identity.User` — the user's identity handle — populated at signup from the OIDC `preferred_username` claim (and a dev-login default). This is the foundation the personal-account model names things off of; `ge3.2` (org provisioning) then names the personal Organization from `user.username`.

## Context
Child `.3` of the **Accounts & Organizations** epic (`fluxvale-ge3`). Prerequisite for `ge3.2`. It came out of ge3.2 planning: naming the personal org from the email local-part was a poor proxy (collides across domains); a real username is the GitHub-style source of truth.

**Authentik emits it by default.** FluxVale already requests `scope: "openid email profile"`, and Authentik's default `profile` scope mapping returns `"preferred_username": request.user.username` (verified against `blueprints/system/providers-oauth2.yaml`). So `user_info["preferred_username"]` is available at OIDC registration with no extra Authentik config. Authentik usernames are unique within the instance, mapping cleanly to our unique identity.

## Decisions

### Attribute
- `username`, `:string`, `allow_nil? false`, `public? true`, on User.
- Identity: `unique_username` on `[:username]` (unique per FluxVale instance).
- Validation: slug-like format `^[a-z0-9][a-z0-9-]*[a-z0-9]$` (consistent with the org `slug` validation, so the org can be named directly from it) + `string_length` 3..39.
- Added to the `:create` action's accept list.

### Set once, not overwritten on re-login
`username` is **not** added to `register_with_authentik`'s `upsert_fields`. `SetUserFromOidc` still sets it on the changeset, so it persists on first create, but a subsequent OIDC login (upsert-update) will NOT overwrite it. Rationale: the personal org is named from it; silently renaming on an Authentik-side username change would orphan the naming and could clash.

### OIDC population (`SetUserFromOidc`)
Read `user_info["preferred_username"]` and **sanitize** to the slug format (downcase; replace any non-`[a-z0-9-]` with `-`; trim leading/trailing `-`). Authentik usernames are usually already slug-friendly, but we don't trust the claim verbatim. If sanitization yields an invalid/empty result, fall back to the email local-part sanitized, then to `user-<first8(oidc_sub)>`. Uniqueness is enforced by the identity; an actual collision (two distinct Authentik users with the same username) is rejected at registration with a clear error (acceptable for single-tenant where Authentik usernames are unique).

### Dev-login
`AuthController.dev_login` sets `username: "dev"` (it already upserts `dev@fluxvale.com`).

### Migration (safe backfill)
The codegen migration will emit `add :username, :text, null: false`. Pre-launch there may be a handful of existing users (dev/staging), so I'll manually edit it to the safe 3-step pattern: add nullable → backfill from email local-part (sanitized) → enforce NOT NULL + unique index. This avoids failing on a non-empty `users` table.

### `types.ts`
Adding a public `username` attribute to User (which is reachable from the JSON:API router via `Pod → user`) **will** change `types.ts` — the User's anonymous schema gains `username`. `npm run generate-types` (offline) is run and the result committed (the documented follow-through per `apps/web/AGENTS.md`).

## Scope Boundaries
**In scope:** `username` attribute + identity + validation; populate via OIDC (sanitized) + dev-login default; set-once semantics; safe migration with backfill; regenerate `types.ts`; tests.
**Out of scope:** profile-editing UI, username-change flows, public profile pages, exposing username via new API endpoints, the org provisioning itself (ge3.2).

## File Plan (estimated ~5 files)
| File | Action |
|------|--------|
| `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` | edit — add `username` attr, `unique_username` identity, validation; add to `:create` accept |
| `apps/platform/lib/flux_vale/domains/identity/changes/set_user_from_oidc.ex` | edit — set `username` from sanitized `preferred_username` (with fallbacks) |
| `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex` | edit — dev-login sets `username: "dev"` |
| `apps/platform/priv/repo/migrations/<ts>_add_username_to_users.exs` | new — codegen, then hand-edited to the safe backfill pattern |
| `apps/platform/priv/resource_snapshots/repo/users/...` | generated snapshot |
| `apps/platform/test/flux_vale/domains/identity/user_username_test.exs` | new — tests |
| `apps/web/src/api/types.ts` | regenerated |

## References
- Parent epic: `fluxvale-ge3`
- Blocks: `fluxvale-ge3.2` (personal-org provisioning — names org from `user.username`)
- OIDC mapping: `apps/platform/lib/flux_vale/domains/identity/changes/set_user_from_oidc.ex`
- Signup actions: `apps/platform/lib/flux_vale/domains/identity/resources/user.ex` (`register_with_authentik`, `:create`)
- Dev-login: `apps/platform/lib/flux_vale_web/controllers/auth_controller.ex`
- Slug-format precedent: `apps/platform/lib/flux_vale/domains/accounts/resources/organization.ex`

## Validation
- OIDC-registered user has a sanitized `username` from `preferred_username`; uppercase/symbols sanitized to the slug format; falls back to email local-part, then `user-<sub8>`. ✅ (9 tests)
- Re-registration (upsert) does NOT overwrite an existing username (set-once — not in `upsert_fields`). ✅
- `:create` accepts an explicit username; `unique_username` identity + format (slug regex) + length (3..39) constraints enforced. ✅
- Migration is the safe backfill pattern (nullable → backfill from email local-part + id-suffix → NOT NULL + unique index); runs cleanly. ✅
- `types.ts` regenerated (User gained public `username`); staleness CI will be green.
- `mix compile --warnings-as-errors`, `mix lint.ci`, `mix dialyzer` (0 errors), `mix coveralls.json` (487 tests, 0 failures). ✅
- Coverage: 94.77% (main 93.64%, +1.13%). ✅

### Test-fixture refactor (consequence of the required attribute)
Adding a required `username` broke 65 existing seed/create user fixtures (NOT NULL violation). Added `FluxVale.DataCase.build_user/1` (derives a unique username) and migrated all callers (56 `Ash.Seed.seed!` + 9 `for_create(:create)`); `ConnCase` now imports `DataCase` so the helper is available in controller/plug tests too.

## Completion
- **Status:** Closed
- **Claimed at:** 2026-07-06
- **Closed at:** 2026-07-07
- **Merged via:** PR #251
- **Outcome:** Added a unique, required `username` to `FluxVale.Identity.User`, populated at signup from the OIDC `preferred_username` claim (sanitized, with fallbacks) or a dev-login default. Refactored 65 test fixtures to a `build_user` helper. Foundation for ge3.2 (org provisioning names the org from `user.username`).
- **Automated review:** APPROVED with minor/nit findings; addressed migration backfill trim/length-cap, `on: :create` validation symmetry, `length`-variable shadow; regex/`--` nits left consistent with the existing org slug.
