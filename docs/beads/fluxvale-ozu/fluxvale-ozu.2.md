# fluxvale-ozu.2 — Add Oban job queue infrastructure

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Enabler · **Deps:** —

## Goal

Introduce the Oban job queue into the platform app — dependency, database migration, runtime/application config — as foundational infrastructure for the background deploy job (`.3`) and the status reconciler (`.4`). **No behavior change** in this task.

## Context

Enabler for the Pod Readiness epic. The job-queue design doc (`.agent_notes/docs/04_job_queue.md`) already nominates Oban. Today there is no background worker — the supervision tree (`application.ex`) lists only Repo, K8s Client GenServer, PubSub, Endpoint; deploy runs synchronously inline. Adding Oban as a standalone, mergeable PR lets `.3` and `.4` proceed against shared infra.

## Decisions

- **Dependency:** add `{:oban, "~> 2.23"}` to `apps/platform/mix.exs` (latest stable is 2.23.0, 2026-05-27; requires Elixir ≥1.15, compatible with our 1.19.5 / Ecto 3.13.5 / Phoenix 1.8.4).
- **Config placement (base in config.exs, env overrides per-file):**
  - `config/config.exs` — base: `config :flux_vale, Oban, repo: FluxVale.Repo, queues: [deployments: 10, reconciler: 1]`. Config merges down, so dev/test/prod all inherit repo + queues.
  - `config/test.exs` — add `testing: :inline` (merged in). With no workers defined yet this is a no-op; `.3`/`.4` may switch to `:manual` when they add real workers that touch K8s.
  - `config/runtime.exs` — no prod override needed (base config suffices); prod tuning deferred to when workers exist.
- **Application:** add `{Oban, Application.get_env(:flux_vale, Oban)}` to `application.ex` children **after** `FluxVale.Repo` (Oban needs the repo started first), before the K8s client / Endpoint.
- **Migration:** `mix ecto.gen.migration add_oban_jobs_table` → body uses `def up do Oban.Migration.run(origin) end` / `def down do Oban.Migration.reset(origin) end` (Oban 2.x single-migration API; `origin` defaults to `DateTime.utc_now()`).
- **Docs:** note the Oban addition in `apps/platform/AGENTS.md` worker-conventions section if present (check; add only if a section exists).
- **PR shape:** single infra-only PR — no behavior change, no worker code.

## Scope Boundaries

**In scope:** dep + migration + config + supervision + test config.
**Out of scope:** any worker implementation (`.3`/`.4`); queues beyond what's needed.

## References

- Parent: `fluxvale-ozu`
- `.agent_notes/docs/04_job_queue.md`
- `apps/platform/lib/flux_vale/application.ex`, `apps/platform/config/runtime.exs`

## Validation

- `mix deps.get` resolved Oban 2.23.0; `mix compile --warnings-as-errors` clean.
- `mix test` — 573 tests, 0 failures (Oban in supervision tree + `testing: :inline`).
- `mix lint.ci` (format + credo) clean; `mix dialyzer` — 0 errors.
- `MIX_ENV=test mix coveralls.json` — 95.77%, no regression; quality-gate patch check clean.
- Oban migration applied cleanly to the test DB (creates `oban_jobs` table only).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-13
- **Merged via:** PR #280
- **Outcome:** Oban 2.23 added (dep + migration + config + supervision + inline test mode); infra-only enabler unblocking ozu.3/ozu.4.
