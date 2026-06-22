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

## Scope Boundaries

**In scope:** DeriveFromAppVersion change, ResolveClusterFromRegion change, `region` argument on create action, EU cluster seed, tests.

**Out of scope:** Frontend changes (→ `fluxvale-q6q.2`), making app_version_id hard-required at the backend level, multi-region support, removing the Cluster resource.

## References

- Parent epic: `fluxvale-q6q`
- Backend: `pod.ex` (create action L104-119, resolve_kubeconfig_from_cluster L465-495), `cluster.ex` (region L166-170, environment enum), `seeds.ex` (L27-30)
- K8s client: `clients/k8s/client.ex` (in-cluster auto-discovery L198-199, L255-270)
- Existing change modules: `pod/set_user_from_actor.ex`, `pod/generate_slug_and_subdomain.ex` (pattern to follow)

## Validation

- `mix test` passes; `mix coveralls.json` coverage does not drop vs main
- Tests cover: derive image/port from app_version_id, region→cluster resolution (found, not found), cluster_id override, seed idempotency
- `mix lint.ci` and `mix dialyzer` pass
