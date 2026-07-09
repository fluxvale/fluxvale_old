# fluxvale-ozu.2 — Add Oban job queue infrastructure

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Enabler · **Deps:** —

## Goal

Introduce the Oban job queue into the platform app — dependency, database migration, runtime/application config — as foundational infrastructure for the background deploy job (`.3`) and the status reconciler (`.4`). **No behavior change** in this task.

## Context

Enabler for the Pod Readiness epic. The job-queue design doc (`.agent_notes/docs/04_job_queue.md`) already nominates Oban. Today there is no background worker — the supervision tree (`application.ex`) lists only Repo, K8s Client GenServer, PubSub, Endpoint; deploy runs synchronously inline. Adding Oban as a standalone, mergeable PR lets `.3` and `.4` proceed against shared infra.

## Decisions

- **Dependency:** add `:oban` to `apps/platform/mix.exs` (version compatible with the Phoenix/Ecto in `mix.lock`).
- **Migration:** Oban jobs table via `Oban.Migrations` (`mix ecto.gen.migration add_oban_jobs_table`).
- **Config:** wire into `config/runtime.exs` + dev/test with queues `:deployments`, `:reconciler`; `repo: FluxVale.Repo`.
- **Application:** start Oban in the supervision tree (`application.ex` children).
- **Testing:** Oban testing mode in `config/test.exs` (e.g. `testing: :inline`) so the existing suite is unaffected.
- **Docs:** note the Oban addition in `apps/platform/AGENTS.md` worker-conventions section if present.

## Scope Boundaries

**In scope:** dep + migration + config + supervision + test config.
**Out of scope:** any worker implementation (`.3`/`.4`); queues beyond what's needed.

## References

- Parent: `fluxvale-ozu`
- `.agent_notes/docs/04_job_queue.md`
- `apps/platform/lib/flux_vale/application.ex`, `apps/platform/config/runtime.exs`

## Validation

- `mix deps.get` + `mix ecto.migrate` succeed.
- `mix test` passes (no flakiness under Oban testing mode).
- `MIX_ENV=test mix coveralls.json` — no regression; `mix dialyzer`, `mix credo` clean.
- Oban appears in the running supervision tree (local `mix phx.server` smoke).

## Completion

_(filled on merge)_
