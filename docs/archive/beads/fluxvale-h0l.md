# beads Task: fluxvale-h0l — Async pod deletion via AshOban trigger

## Goal

Move pod K8s teardown off the HTTP request thread onto an AshOban background
trigger, so deletion always succeeds from the user's perspective and K8s cleanup
gets Oban retries + dashboard observability.

## Context

**The bug.** The current `destroy` action (`pod.ex:193-226`) runs K8s teardown
**synchronously in a `before_action` hook** and calls
`Ash.Changeset.add_error/2` on any K8s failure. `add_error/2` cancels the
changeset, so for any deployed pod (`:running`/`:stopped`/`:deploying`/`:starting`/`:error`
with a namespace — exactly the states where the UI shows Delete), an unreachable
cluster, missing kubeconfig, or stuck-terminating resource **aborts the destroy
entirely**: the DB row is never removed and an error is returned to the frontend.
Active pods in staging/production can't be deleted whenever the K8s API isn't
reachable. (The resilient sibling `destroy_k8s`, `pod.ex:376-404`, proves this
wasn't intended — it uses `after_action` and sets `:error` instead of aborting.)

**Why async.** Deploy/start already enqueue an AshOban job and return
immediately; destroy is the only lifecycle op that does heavy K8s work on the
request thread. The engineer chose the AshOban-trigger + `:deleting`-state
direction (mirrors `:deploy`) over a standalone Oban worker, for richest
per-pod observability and convention alignment.

## Decisions

- **AshOban `:teardown` trigger + `:deleting` status** (engineer-approved).
  The pod row survives during teardown so the trigger can re-fetch it and the UI
  can show a "deleting" state; the row is hard-deleted only after K8s teardown
  succeeds. Mirrors the existing `:deploy` trigger one-shot shape
  (`scheduler_cron false`, `on_error` handler, named worker/scheduler modules).

- **DELETE route stays; `:destroy` becomes a generic `:action`.** The row must
  survive the request, so `:destroy` can't be a destroy-type action. `delete`
  routes accept `[:destroy, :action]` (`deps/ash_json_api/.../verify_actions.ex:14`).
  Precedent for a struct-returning generic action: `cluster.ex:89`
  `perform_health_check` (`returns :struct`, `constraints instance_of: __MODULE__).
  The action takes a `:id` arg (path param, `public?: true`) and returns the pod.

- **`:deleting` reachable from any state.** Add a special-case in
  `status_transition.ex` mirroring the existing `:error` special-case (allow
  `:deleting` regardless of `old_status`). You can always tear down.

- **Two delete paths in the user-facing `:destroy` action:**
  - Pod with no namespace (never deployed / `:pending`) → hard-delete
    synchronously, no trigger (preserves current fast path; nothing to tear down).
  - Pod with a namespace → flip to `:deleting` + enqueue `:teardown` trigger +
    return the pod (HTTP 200). The actual row deletion happens in
    `perform_teardown` after K8s cleanup.

- **`perform_teardown`** (new `update` action + `Pod.PerformTeardown` change
  module, mirroring `PerformDeploy`): resolve cluster/kubeconfig → run the
  existing `teardown_k8s_resources/2` (already idempotent via `safe_delete`
  treating `:not_found` as success) → on success `Ash.destroy!/1` the row
  (domains are DB-deleted inside `teardown_k8s_resources`, satisfying the FK
  `ON DELETE RESTRICT` before the pod is removed) → on failure set `:error` +
  `status_message`.

- **Authorization.** Changing `:destroy` to a generic action means the existing
  `policy action_type(:destroy)` no longer matches. Add `policy action(:destroy)
  do authorize_if relates_to_actor_via(:user) end` — to verify during
  implementation that `relates_to_actor_via` evaluates for a generic action
  returning a struct; fallback is an explicit ownership check
  (`pod.user_id == actor.id`) inside the run function.

- **Cross-app: frontend types + status display.** Adding `:deleting` to the
  public `status` enum regenerates `types.ts` (must be committed — CI
  `types-staleness` job enforces it). Frontend `:deleting` handling: show a
  "Deleting…" badge; `PodActions` already only offers actions for known statuses,
  so `:deleting` pods render with no action menu (can't act on a deleting pod).
  Treated as one cohesive PR (the frontend change is a direct consequence of the
  new status, not an independent deliverable).

### Open decisions (to confirm during implementation)

Both confirmed by the engineer:

- **Retry behavior on K8s failure.** Mirror `:deploy` (mark `:error`, user
  retries) vs. bounded Oban auto-retry (rides out transient K8s outages).
  **Confirmed: bounded auto-retry** — the bug is specifically about K8s
  unreachability, and `teardown_k8s_resources` is idempotent so retries are safe.
  `perform_k8s_teardown` returns `{:error, _}` on K8s failure (Oban retries,
  status stays `:deleting`); on `max_attempts` exhaustion, `mark_teardown_error`
  leaves the pod in `:error` with a message.
- **Queue.** **Confirmed: reuse `:deployments`** rather than a dedicated
  `:teardown` queue — teardown is light; a separate queue adds config for little gain.

### Decisions added during implementation (automated review, PR #322)

- **`Ash.destroy` return is now checked** in both `perform_k8s_teardown` and the
  never-deployed `:delete` path. The first version discarded the result, which
  would have silently orphaned a pod (K8s gone, row stuck `:deleting`, Oban
  reporting success) if the row delete failed — a regression vs. the old
  synchronous destroy which at least surfaced the error. (review-ash-framework.)
- **`billing_usage_records.pod_id` FK changed to `on_delete: :nilify`** (+
  nullable column). Running pods are metered every 15m, so any running pod has
  usage records; the RESTRICT FK would have permanently blocked deletion of
  metered pods (defeating this PR's goal). Nilify retains the accounting record
  with a null `pod_id` ("pod deleted"). Migration
  `20260731084318_nilify_usage_records_on_pod_delete.exs`.
- **Re-delete guard:** calling `DELETE` on a pod already in `:deleting` no longer
  enqueues a duplicate `:teardown` job (teardown is idempotent on the K8s side,
  but the duplicate `Ash.destroy` would spuriously fail).
- **State machine:** added `deleting: [:error]` to `@valid_transitions` for
  self-documentation (the exit is driven by `mark_teardown_error`'s
  `force_change_attribute`).
- **Two defensive `Ash.destroy` error branches** are marked `coveralls-ignore`
  with justifications (they became untestable precisely because the nilify fix
  removed the realistic failure cause). Flagged for engineer confirmation.

## References

- Bug site: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex:193-226` (`destroy`)
- Resilient sibling: `pod.ex:376-404` (`destroy_k8s`)
- Deploy trigger to mirror: `pod.ex:104-111` (trigger), `pod.ex:268-274` (`perform_deploy`), `pod.ex:303-318` (`mark_deploy_error`)
- Teardown helpers: `pod.ex:809-857` (`teardown_k8s_resources`, `safe_delete`)
- State machine: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/status_transition.ex`
- Generic-action precedent: `apps/platform/lib/flux_vale/domains/infrastructure/resources/cluster.ex:89`
- Route/action-type rule: `deps/ash_json_api/lib/ash_json_api/resource/verifiers/verify_actions.ex:14`
- Frontend delete wiring: `apps/web/src/api/hooks.ts:310` (`useDeletePod`), `apps/web/src/api/client.ts:224`
- Pod lifecycle conventions: `apps/platform/AGENTS.md` ("Pod lifecycle (fluxvale-ozu)", "AshOban triggers for background work")

## Validation

- `mix test test/flux_vale_web/controllers/pod_api_test.exs` — update the existing
  destroy test + add: (a) pending pod deletes synchronously; (b) deployed pod
  delete flips to `:deleting` and enqueues the trigger; (c) `perform_teardown`
  deletes K8s resources + hard-deletes the row on success; (d) K8s failure marks
  `:error` + message and the row survives. Oban test mode is `:inline`, so
  triggers fire synchronously — re-fetch the record to observe post-trigger state.
- `MIX_ENV=test mix coveralls.json` — coverage delta within threshold.
- `mix lint.ci` + `mix credo` clean.
- `mix clean && mix compile` then `npm run generate-types` (from `apps/web`) —
  commit the regenerated `types.ts`; `npm run typecheck` + `npm run lint` clean.
- Manual: against the local kind cluster, deploy a pod, delete it, observe it go
  `:deleting` then disappear, and confirm K8s namespace/resources are gone.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-31
- **Merged via:** PR #322
- **Outcome:** Pod deletion moved off the request thread onto an AshOban `:teardown` trigger with a `:deleting` status; deployed pods now delete reliably (teardown retries transient K8s failures via Oban) instead of failing synchronously when the cluster is unreachable.
