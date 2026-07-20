---
name: review-ash-framework
description: Deep code review skill for Ash Framework resources, changes, validations, policies, and domains. Checks for Ash idioms, security policies, proper data layer configuration, and JSON:API patterns.
when_to_use: Activate when reviewing changes to Ash resources, domains, changes, validations, or calculations. Called from quality-gate Step 9 when Ash-related files changed.
---

# Ash Framework Code Review

This skill guides a focused, one-shot code review of Ash Framework code changes. It is designed to be invoked as a subagent task from the quality-gate skill (Step 9) when Ash resource, domain, or extension files are modified.

## When to Use

- When `apps/platform/lib/flux_vale/domains/**` files are in the PR diff
- When `apps/platform/lib/flux_vale/**/resources/**` files change
- When changes to Ash-related extensions (AshAuthentication, AshJsonApi, AshPostgres, etc.) are detected
- When custom changes, validations, or calculations are added

**Never use this skill for:** Pure Phoenix controllers, LiveViews, or non-Ash Elixir code (use `review-elixir-phoenix` for those).

## Review Checklist

### Domain Structure

1. **Thin Interface (`defdelegate` only)**
   - A domain module (`use Ash.Domain`) must be a clean interface — it declares its `resources` block and exposes public operations via `defdelegate` to a sibling `<Domain>.Operations` module, but **never** defines business logic directly (`def`)
   - A `def` on the domain (other than compile-time macros) is a finding (severity: **medium**) — the logic belongs in `<Domain>.Operations`, re-exported via `defdelegate`
   - Reference: `apps/platform/AGENTS.md` → "Ash Domain Conventions"
   - **Known legacy exception:** `FluxVale.Accounts` has `provision_personal_org/1` defined directly on the domain (`lib/flux_vale/domains/accounts.ex`). Do **not** flag pre-existing legacy code, but flag any *new* `def` added to `Accounts` (it should go in a new `FluxVale.Accounts.Operations`). `fluxvale-3th` tracks the refactor.
   - Canonical pattern (`Billing` / `Identity`):
     ```elixir
     # lib/flux_vale/domains/billing.ex — interface only
     defdelegate ensure_wallet(org), to: Operations
     defdelegate post(wallet, type, amount, reason, opts \\ []), to: Operations

     # lib/flux_vale/domains/billing/operations.ex — orchestration lives here
     defmodule FluxVale.Billing.Operations do
       def ensure_wallet(%Organization{} = org) do ... end
     end
     ```

### Resource Structure

1. **Module Definition**
   - Verify `use Ash.Resource` has all required options:
     - `otp_app` is set correctly
     - `domain` points to the correct domain module
     - `data_layer` is specified (e.g., `AshPostgres.DataLayer`)
     - Required extensions are listed (e.g., `AshAuthentication`, `AshJsonApi.Resource`)
   - Example:
     ```elixir
     use Ash.Resource,
       otp_app: :flux_vale,
       domain: FluxVale.Identity,
       data_layer: AshPostgres.DataLayer,
       extensions: [AshAuthentication]
     ```

2. **Postgres Configuration**
   - `postgres do` block must have:
     - `table "table_name"` with clear, plural name
     - `repo FluxVale.Repo` (or appropriate repo)
   - Check that table name matches the resource's purpose

3. **Code Interface**
   - `code_interface` should define shortcuts for common operations:
     ```elixir
     code_interface do
       domain FluxVale.Infrastructure
       define :create
       define :read
       define :get_by_id, args: [:id]
     end
     ```
   - Verify `define` names are clear and follow project conventions
   - Check that `args` are specified for parameterized queries

### Actions

1. **Action Defaults**
   - Use `defaults` to expose standard CRUD actions concisely:
     ```elixir
     defaults [:read, :destroy, create: [:email], update: []]
     ```
   - Be explicit about which attributes each action accepts

2. **Custom Actions**
   - Custom `read` actions with arguments must have:
     - `argument` definitions with types and `allow_nil?`
     - `get? true` for single-record lookups
     - `filter` using `expr()` for safe, compile-time checked queries
     ```elixir
     read :get_by_id do
       argument :id, :uuid, allow_nil?: false
       get? true
       filter expr(id == ^arg(:id))
     end
     ```

3. **Create Actions**
   - `accept` list is explicit — never accept all attributes blindly
   - Custom changes are specified in the action block
   - Check `require_atomic?` is set correctly when using non-atomic validations/changes
     ```elixir
     create :create do
       accept [:name, :cluster_id, :image]
       change FluxVale.Infrastructure.Pod.SetUserFromActor
     end
     ```

4. **Update Actions**
   - `accept` limits which attributes can be updated
   - Lifecycle actions (deploy, stop, start) should be `update` actions with `accept []`
   - `require_atomic? false` when using non-atomic validations

5. **Destroy Actions**
   - Check for `before_action` hooks that clean up external resources (K8s, files, etc.)
   - Verify destroy policies are stricter than read policies

6. **Action Safety**
   - Never use raw SQL in actions — use Ash query expressions
   - Avoid side effects in `before_action` that can't be rolled back
   - Use `after_action` for side effects that should happen post-commit

### Attributes

1. **Primary Keys**
   - Use `uuid_primary_key :id` for new resources (not auto-incrementing integers)
   - Set `public? true` on IDs if they need to be exposed in APIs

2. **Attribute Definitions**
   - Every attribute should specify:
     - Type (`:string`, `:integer`, `:uuid`, `:map`, `:decimal`, etc.)
     - `allow_nil?` (explicit — don't rely on defaults)
     - `public?` (explicit for API exposure)
     - `default` where appropriate
   - Example:
     ```elixir
     attribute :name, :string do
       allow_nil? false
       public? true
     end
     ```

3. **Timestamps**
   - Use `create_timestamp` and `update_timestamp` for audit trails
   - Set `public? true` if timestamps are exposed in APIs
   - Consider if `inserted_at` / `updated_at` naming is consistent with project conventions

4. **Custom Types**
   - Check custom types (like `FluxVale.Infrastructure.Pod.Status`) are properly defined
   - Verify they have valid values and default states

### Relationships

1. **Belongs To**
   - Verify `allow_nil?` is correct:
     - `false` for required relationships
     - `true` only if truly optional
   - Check if `public?` is set appropriately
   - Foreign key fields should be indexed in migrations
   ```elixir
   belongs_to :cluster, Cluster do
     allow_nil? false
     public? true
   end
   ```

2. **Has Many / Has One**
   - Check `destination_attribute` is specified
   - Verify related resources have matching relationship definitions

3. **Relationship Integrity**
   - Ensure relationships don't create circular dependencies
   - Check that related resources are in the same domain or properly referenced

### Policies & Authorization

1. **Policy Coverage**
   - Every action type should have a policy:
     - `action_type(:read)`
     - `action_type(:create)`
     - `action_type(:update)`
     - `action_type(:destroy)`
   - Never leave actions unprotected

2. **Policy Rules**
   - Use `relates_to_actor_via` for user-scoped resources
   - Use `actor_present` for any-authenticated-user access
   - Use `always` only for truly public resources (and document why)
   ```elixir
   policy action_type(:read) do
     authorize_if relates_to_actor_via(:user)
   end
   ```

3. **Create Policy Ownership (CRITICAL)**
   - `actor_present()` on create only checks that an actor exists — it does **not** validate that the actor owns the parent resource referenced via a `belongs_to` FK
   - Without an explicit check, any authenticated user can create a child record on another user's parent (e.g., a `Domain` on another user's `Pod`), enabling resource injection or DoS
   - **Always require** an explicit ownership validation for resources whose create action accepts a parent FK (e.g., `pod_id`, `cluster_id`):
     ```elixir
     # Custom validation module
     defmodule MyApp.Resource.ValidateParentOwnership do
       use Ash.Resource.Validation

       @impl Ash.Resource.Validation
       def validate(changeset, _opts, context) do
         parent_id = Ash.Changeset.get_attribute(changeset, :parent_id)
         actor = context.actor

         if is_nil(parent_id) or is_nil(actor) do
           :ok
         else
           case MyApp.Parent.get_by_id(parent_id, actor: actor) do
             {:ok, _} -> :ok
             {:error, _} -> {:error, field: :parent_id, message: "not found"}
           end
         end
       end

       @impl Ash.Resource.Validation
       def atomic?, do: false
     end
     ```
   - Reference it in the resource's `validations` block: `validate MyApp.Resource.ValidateParentOwnership, on: :create`
   - The parent's `get_by_id` read action already enforces `relates_to_actor_via(:user)`, so a non-owner gets `{:error, _}` and the create is rejected

4. **Authorization Bypass**
   - Check that `authorize?: false` is only used in:
     - Internal system operations (not user-facing)
     - Admin/background job contexts
     - Cases where actor context is genuinely unavailable
   - Never use `authorize?: false` on user-facing actions without explicit justification

5. **Actor Context**
   - Verify actor is properly passed in controller/LiveView calls
   - Check that `current_user` is loaded and passed as `actor` in API calls

### Validations

1. **Validation Placement**
   - Use `validations do` block for resource-level validations
   - Specify `on:` which actions the validation applies to
   - Use `where:` for conditional validations
   ```elixir
   validate present(:user_id), on: :create
   validate match(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/), on: :create
   ```

2. **Custom Validations**
   - Custom validation modules must implement:
     - `init/1` — returns `{:ok, opts}`
     - `validate/3` — returns `:ok` or `{:error, field: _, message: _}`
     - `atomic?/0` — returns boolean
     - `describe/1` — returns error description metadata
   - Check `atomic?` is correct — `false` for validations that need loaded data

3. **Validation Best Practices**
   - Validate at the boundary (resource level), not just in changesets
   - Use `validate compare` for numeric ranges
   - Use `validate string_length` for string bounds
   - Provide clear `message:` values

4. **State Machine Validations**
   - State transitions should have dedicated validation modules
   - Document valid transitions in module doc
   - Allow `:error` state from any state for failure recovery
   - Use `cond` for complex transition logic, not nested `if`
   - **When a new state was added, verify the teardown/reset transitions are covered** — `<new> → :pending` / `<new> → :error` (or whatever the "reset to initial state" target is), not just the happy-path transitions. Actions like `destroy`/`destroy_k8s` that reset a record to its initial state must work from the new state: check the new state is in those actions' status guards AND in `@valid_transitions`. Existing tests usually advance records through "happy" states (`pending → … → running`), so teardown-from-new-state has **zero coverage by default** — flag it and ask for a regression test. (ozu.4 added `:starting` to a destroy guard but missed `:starting → :pending` in `@valid_transitions`; the suite stayed green and only this review caught it.)

### Changes

1. **Custom Changes**
   - Custom change modules must implement:
     - `change/3` — receives changeset, opts, context
     - Should return modified changeset
   - Use `Ash.Changeset.force_change_attribute` for computed values
   - Use `Ash.Changeset.after_action` for side effects post-commit
   - Use `Ash.Changeset.before_action` for pre-commit validation/setup

2. **Anonymous Changes**
   - Anonymous `change fn changeset, _context -> ... end` is acceptable for simple logic
   - For complex logic (>5 lines), prefer a dedicated module
   - Check that anonymous changes handle error cases properly

3. **External Data in Changes**
   - When a change consumes data from external sources (OIDC `user_info`, OAuth tokens, webhooks), validate ALL required fields before using them
   - Never trust that external data will be present — use explicit nil/empty checks:
     ```elixir
     email = user_info["email"]
     if is_nil(email) or email == "" do
       Ash.Changeset.add_error(changeset, field: :email, message: "Email required for registration")
     else
       Ash.Changeset.change_attribute(changeset, :email, email)
     end
     ```
   - Use `Ash.Changeset.add_error` with a clear, user-facing message rather than letting Ash produce a cryptic validation error from a nil attribute

3. **Change Order**
   - Remember execution order: `change` runs before validations
   - Use this for setting computed fields that validations depend on
   - Document intentional ordering in comments

4. **AshOban Scheduled Triggers & `updated_at` Pollution**
   - A scheduled trigger's action (`scheduler_cron` set, runs every sweep) commits on **every run even with no attribute changes**, so the resource's `update_timestamp` (e.g. `updated_at`) fires each sweep.
   - If a periodic-sweep trigger computes "how long has this record been in state X" (a stuck-job timeout, a grace period, a debounce), flag any use of `updated_at` as the staleness signal — it's bumped every sweep by the trigger itself and is useless. Recommend a dedicated timestamp set by the event that *starts* the interval (e.g. a `deployed_at` written when the deploy action flips status to `:deploying`). (ozu.4 planned a stuck-deploy timeout on `updated_at` and had to add a `deployed_at` column mid-implementation.)

### JSON:API

1. **Resource Type**
   - `json_api do` block must have `type` (kebab-case plural)
   - Type should be consistent with resource name
   ```elixir
   json_api do
     type "pod"
   end
   ```

2. **Routes**
   - `base` path should be RESTful and consistent
   - Standard routes: `get`, `index`, `post`, `patch`, `delete`
   - Custom action routes use `patch` for updates (lifecycle actions)
   ```elixir
   routes do
     base "/pods"
     get :read
     index :read
     post :create
     patch :update, route: "/:id"
     patch :deploy, route: "/:id/deploy"
   end
   ```

3. **Includes**
   - Specify `includes` for relationships that can be side-loaded
   - Don't include relationships that would cause N+1 without proper loading

### Authentication (AshAuthentication)

1. **Token Configuration**
   - `tokens` block should specify:
     - `enabled? true`
     - `token_resource` pointing to the token resource
     - `signing_secret` pointing to secrets module
     - `require_token_presence_for_authentication?` for revocation support

2. **Strategies**
   - Magic link strategy should have:
     - `identity_field` (usually `:email`)
     - `registration_enabled?` if allowing auto-registration
     - `token_lifetime` with reasonable expiry
     - `sender` module for email delivery
   - Check `token_lifetime` uses `Application.compile_env` for environment-specific values

3. **OIDC/OAuth Strategies**
   - `oidc` strategy should specify:
     - `client_id`, `client_secret`, `base_url`, `redirect_uri` — all pointing to the secrets module
     - `authorization_params` with appropriate scopes (e.g., `scope: "openid email profile"`)
     - `nonce(true)` to prevent replay attacks
     - `register_action_name` pointing to a custom registration action
   - Registration actions (e.g., `register_with_authentik`) MUST:
     - Validate that all required fields from `user_info` are present before using them (especially `email`)
     - Handle nil/empty values from the OIDC provider explicitly — use `Ash.Changeset.add_error` with a clear message rather than letting Ash produce a cryptic validation error
     - Use upsert on a unique identity (e.g., `upsert_identity :unique_email`) to handle returning users
   - Route awareness: AshAuthentication auto-prefixes OIDC routes with the subject name (e.g., `/auth/user/authentik`). Verify the configured `redirect_uri` accounts for this prefix

4. **Secrets Module**
   - Secrets should use `System.get_env` with production hard-fail pattern
   - Never store secrets in module attributes at runtime
   - Per-key defaults must be type-appropriate:
     - URL secrets (`base_url`, `redirect_uri`) can default to localhost URLs in dev/test
     - Non-URL secrets (`client_id`, `client_secret`) should default to `nil` and return `:error` when missing, never silently return a URL as a fallback
   - Avoid `String.to_atom/1` to derive config keys from env var names — use explicit pattern matching instead

### Identities

1. **Unique Constraints**
   - Use `identities do` for unique constraints beyond the primary key
   - Name identities clearly (e.g., `unique_email`, `unique_slug_per_cluster`)
   - Composite identities should include all fields that make the tuple unique
   ```elixir
   identities do
     identity :unique_email, [:email]
     identity :unique_slug_per_cluster, [:slug, :cluster_id]
   end
   ```

2. **Migration Indexes**
   - Every identity MUST have a corresponding index in migrations
   - Check that migration files include `create unique_index` for identities

### Calculations & Aggregates

1. **Calculations**
   - Use `calculate` for computed values that don't require aggregating other resources
   - Load requirements should be documented
   - Prefer calculations over complex query logic in controllers

2. **Aggregates**
   - Use `count`, `sum`, `avg`, etc. for cross-resource statistics
   - Ensure `filter` is specified for filtered aggregates
   - Check that aggregates don't cause N+1 queries

### Error Handling

1. **Changeset Errors**
   - Custom changes should use `Ash.Changeset.add_error` for failures
   - Error messages should be user-friendly and actionable
   - Include field context when relevant: `{:error, field: :status, message: "..."}`

2. **AshJsonApi Error Serialization (CRITICAL)**
   - `add_error` with bare strings or non-Ash structs (e.g., `FluxVale.Clients.K8s.Error`) produces HTTP 500 (`UnknownError`) or crashes (`KeyError: key :class not found`) — AshJsonApi cannot serialize them
   - **Always use the keyword-list form** with a `:field` and `:message` to produce a proper 400:
     ```elixir
     # WRONG — produces 500 or crash
     Ash.Changeset.add_error(changeset, "K8s cleanup failed: connection refused")
     Ash.Changeset.add_error(changeset, %FluxVale.Clients.K8s.Error{message: "..."})

     # CORRECT — produces 400 with JSON:API error body
     Ash.Changeset.add_error(changeset,
       field: :name,
       message: "K8s cleanup failed: #{formatted_message}"
     )
     ```
   - Any `public?` attribute works as `:field` — it just needs to be a real attribute so the error serializes

3. **Action Results**
   - Pattern match on `{:ok, result}` and `{:error, error}` from Ash actions
   - Never silently ignore errors from Ash operations
   - Use `authorize?: false` only internally, with justification

4. **Defensive Code**
   - Coveralls-ignore blocks should be used for genuinely unreachable defensive code
   - Document why the code is hard to test in the ignore comment

### Performance

1. **Query Efficiency**
   - Check for missing `filter` on read actions that load large datasets
   - Verify `get? true` is used when only one record is expected
   - Use `load` to preload relationships instead of N+1 queries

2. **Atomic vs Non-Atomic**
   - `require_atomic? false` is required when using non-atomic validations or changes
   - Non-atomic actions can't run inside transactions — document why this is safe
   - Consider if the action should be atomic for data integrity

3. **After Action Hooks**
   - `after_action` hooks run outside the transaction
   - If they fail, the DB commit has already happened — handle this gracefully
   - Document the stale data limitation (response shows pre-operation state)

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: apps/platform/lib/flux_vale/domains/identity/resources/user.ex
LINE: 47
ISSUE: Missing policy for destroy action
SEVERITY: critical
FIX:
  # Before
  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
    end
    policy action_type(:create) do
      authorize_if actor_present()
    end
    policy action_type(:update) do
      authorize_if relates_to_actor_via(:user)
    end
  end

  # After
  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
    end
    policy action_type(:create) do
      authorize_if actor_present()
    end
    policy action_type(:update) do
      authorize_if relates_to_actor_via(:user)
    end
    policy action_type(:destroy) do
      authorize_if relates_to_actor_via(:user)
    end
  end
```

Severity levels:
- **critical**: Missing authorization, data exposure risk, or unprotected destructive actions
- **high**: Missing validations, incorrect atomic settings, or broken relationships
- **medium**: Missing identities, incomplete JSON:API routes, or suboptimal change ordering
- **low**: Missing documentation, inconsistent naming, or missing timestamps

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when Ash-related files change:

```
Task: Review the following Ash Framework diff using the review-ash-framework skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Ash resource
```
