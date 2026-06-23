# Derive image/port from AppVersion + region→cluster resolution on pod create

## Goal

Modify the Pod `create` action so that when `app_version_id` is provided, `image` and `port` are derived from the AppVersion record (ignoring any client-sent values). Add a `region` argument to the create action that resolves to the active cluster with that region. Seed an EU cluster record that uses in-cluster config (kubeconfig_path: nil).

## Context

First child (enabler) of epic `fluxvale-q6q` (Rework create pod flow). The frontend child (`fluxvale-q6q.2`) depends on this landing first — it needs the new contract (accept region, derive image/port) before it can stop sending image/port/cluster_id.

The backend already supports in-cluster config: when `cluster.kubeconfig_path` is nil, `resolve_kubeconfig_from_cluster` (`pod.ex:466`) calls `Client.kubeconfig()`, which auto-discovers the service account token in staging/prod and `KUBECONFIG_PATH` in dev (`client.ex:198-199`). So the EU cluster record just needs `kubeconfig_path: nil`.

The Pod `create` action (`pod.ex:104-119`) currently accepts `:name, :cluster_id, :image, :port, :cpu_cores, :memory_mb, :storage_gb, :env_vars, :app_version_id`. The AppVersion resource (`AppVersionAttributes`) carries `image`, `port`, `default_cpu_cores`, `default_memory_mb`, `default_storage_gb`, `default_env_vars`.

## Decisions

### Image/port derivation

Add a change to the create action (after `SetUserFromActor`, before `GenerateSlugAndSubdomain`) that:
1. If `app_version_id` is provided, loads the AppVersion and sets `image` and `port` from it (overriding any client-sent values).
2. If `app_version_id` is nil, keeps existing behavior (client-sent image/port). This preserves backward compat for the "custom path" that the UI hides but the backend still supports.

New module: `FluxVale.Infrastructure.Pod.DeriveFromAppVersion` (follows the existing `SetUserFromActor` / `GenerateSlugAndSubdomain` pattern).

### Region→cluster resolution

Add a `region` argument (string, optional) to the create action. A change module resolves it:
1. If `cluster_id` is already set (client sent it directly), skip region resolution.
2. If `region` is provided and `cluster_id` is not, look up `Cluster` where `region == region` and `status == :active`. If found, set `cluster_id`. If not found, add an error.
3. If neither is provided, error (cluster is required).

For MVP, "eu" is the only valid region. The lookup is a simple query, not a hardcoded enum.

New module: `FluxVale.Infrastructure.Pod.ResolveClusterFromRegion`.

### EU cluster seed

Add a `seed_clusters!/0` function to `seeds.ex` that creates a single cluster:
- `name: "EU (Default)"`, `slug: "eu-default"`
- `provider: :kind` (works for dev; in prod it's whatever K8s the platform runs on)
- `region: "eu"`
- `environment: :production` (or read from app config to vary by env)
- `kubeconfig_path: nil` (auto-discovery)
- `api_endpoint: ""` (unused when kubeconfig_path is nil)
- `status: :active`

Idempotent: check if a cluster with `slug: "eu-default"` already exists before creating. Call `seed_clusters!()` from the existing `run/0` function.

### Change ordering

The create action's change chain becomes (order matters):

```elixir
create :create do
  accept [:name, :cluster_id, :image, :port, :cpu_cores,
          :memory_mb, :storage_gb, :env_vars, :app_version_id]

  argument :region, :string, allow_nil?: true

  change FluxVale.Infrastructure.Pod.SetUserFromActor
  change FluxVale.Infrastructure.Pod.ResolveClusterFromRegion   # NEW — must run before slug gen
  change FluxVale.Infrastructure.Pod.DeriveFromAppVersion       # NEW — derive image/port
  change FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain  # existing — needs cluster_id
end
```

`ResolveClusterFromRegion` must run before `GenerateSlugAndSubdomain` because slug uniqueness is per-cluster (`identity :unique_slug_per_cluster, [:slug, :cluster_id]`) — the slug change reads `cluster_id` from the changeset.

### `region` argument

`region` is an **action argument** (not a Pod attribute — Pod has no `region` column). Declared via `argument :region, :string, allow_nil?: true`. Read in the change via `Ash.Changeset.get_argument(changeset, :region)`. AshJsonApi passes arguments alongside attributes in the JSON:API request body.

### New module: `ResolveClusterFromRegion`

`pod/resolve_cluster_from_region.ex` — follows the `set_user_from_actor.ex` pattern:

1. Read `cluster_id` (argument or attribute) and `region` (argument).
2. If `cluster_id` already set → skip (backward compat).
3. If `region` provided and `cluster_id` not → query `Cluster` filtered by `region == region` and `status == :active`. If found, `force_change_attribute(:cluster_id, cluster.id)`. If not found, add error.
4. If neither → add error (`cluster_id` is required; the existing `belongs_to :cluster, allow_nil? false` validation also catches this).

### New module: `DeriveFromAppVersion`

`pod/derive_from_app_version.ex`:

1. Read `app_version_id` (argument or attribute).
2. If nil → skip (backward compat — client-sent image/port pass through).
3. If present → load `AppVersion.get_by_id(app_version_id, authorize?: false)`. On success, `force_change_attribute(:image, version.image)` and `force_change_attribute(:port, version.port)`. On failure (not found), add error.

Only `image` and `port` are derived. Resource defaults (cpu/memory/storage/env_vars) remain client-sent — the frontend's `prefillFromApp` already pre-fills them and the user can adjust.

### EU cluster seed

Add `seed_clusters!/0` to `seeds.ex` following the existing get-or-create pattern (`Cluster.get_by_slug("eu-default")` → reuse or `Cluster.create!`):

- `name: "EU (Default)"`, `slug: "eu-default"`
- `provider: :kind`
- `region: "eu"`
- `environment: :production`
- `kubeconfig_path: nil` (in-cluster auto-discovery)
- `api_endpoint: ""`
- `status: :active` (default)

Call `seed_clusters!()` from the existing `run/0` function, before `seed_catalog!()`.

### Files to create/modify

| File | Action |
|------|--------|
| `pod.ex` | Add `argument :region` + 2 new `change` lines to create action |
| `pod/resolve_cluster_from_region.ex` | **Create** — new change module |
| `pod/derive_from_app_version.ex` | **Create** — new change module |
| `seeds.ex` | Add `seed_clusters!/0` + call from `run/0` |
| `pod_test.exs` | Add tests for both changes + region resolution |
| `catalog_seed_test.exs` or new `cluster_seed_test.exs` | Test seed idempotency |

## Scope Boundaries

**In scope:** DeriveFromAppVersion change, ResolveClusterFromRegion change, `region` argument on create action, EU cluster seed, tests.

**Out of scope:** Frontend changes (→ `fluxvale-q6q.2`), making app_version_id hard-required at the backend level, multi-region support, removing the Cluster resource.

## References

- Parent epic: `fluxvale-q6q`
- Backend: `pod.ex` (create action L104-119, resolve_kubeconfig_from_cluster L465-495), `cluster.ex` (region L166-170, environment enum, `get_by_slug` L61-65), `seeds.ex` (L27-30, get-or-create pattern)
- K8s client: `clients/k8s/client.ex` (in-cluster auto-discovery L198-199, L255-270)
- Existing change modules: `pod/set_user_from_actor.ex` (`use Ash.Resource.Change`, `force_change_attribute`), `pod/generate_slug_and_subdomain.ex` (`get_argument` / `get_attribute` pattern)
- AppVersion: `app_version.ex` (`get_by_id` action, `image`/`port` attributes)
- Test pattern: `pod_test.exs` (create describe block, `Cluster.create!` fixture, `Pod.create!` assertions)

## Validation

- `mix test` passes; `mix coveralls.json` coverage does not drop vs main
- Tests cover:
  - `DeriveFromAppVersion`: image/port overridden from AppVersion when `app_version_id` provided; client values pass through when not
  - `ResolveClusterFromRegion`: resolves `region` → active cluster; errors on unknown region; skips when `cluster_id` already set; errors when neither provided
  - Seed: creates EU cluster on first run; idempotent on second run
  - Existing create tests still pass (backward compat)
- `mix lint.ci` and `mix dialyzer` pass

## Completion

- **Status:** Closed
- **Claimed at:** 2026-06-22
- **Closed at:** 2026-06-23
- **Merged via:** PR #204
- **Outcome:** Two new change modules on Pod create: ResolveClusterFromRegion (region→active cluster, backward compat with cluster_id) and DeriveFromAppVersion (force image/port from AppVersion). EU cluster seed with in-cluster config. 380 tests, 94.4% coverage.
