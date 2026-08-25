# fluxvale-ozu.2 — Add Oban job queue infrastructure

**Parent epic:** `fluxvale-ozu` (Pod Readiness Tracking)
**Priority:** P1 · **Phase:** Enabler · **Deps:** —

## Goal

Introduce the Oban job queue into the platform app — dependency, database migration, runtime/application config — as foundational infrastructure for the background deploy job (`.3`) and the status reconciler (`.4`). **No behavior change** in this task.

## Context

Enabler for the Pod Readiness epic. The job-queue design doc (`.agent_notes/docs/04_job_queue.md`) already nominates Oban. Today there is no background worker — the supervision tree (`application.ex`) lists only Repo, K8s Client GenServer, PubSub, Endpoint; deploy runs synchronously inline. Adding Oban as a standalone, mergeable PR lets `.3` and `.4` proceed against shared infra.

## Decisions

- **Dependencies:** `{:oban, "~> 2.23"}` + `{:ash_oban, "~> 0.8.10"}`. ash_oban is the official Ash↔Oban integration (compatible: ash_oban needs ash ≥3.8 / oban ≥2.20; we're on Ash 3.23.1 / Oban 2.23.0). It lets `.3`/`.4` declare triggers/scheduled actions on Ash resources instead of hand-rolling Oban workers + actor plumbing.
- **ash_oban migration API:** the Oban 2.x migration uses `Oban.Migrations.up()` / `down()` (the `Oban.Migration.run/1` form is the older API). ash_oban adds **no extra migration** — it uses the `oban_jobs` table.
- **Config placement (base in config.exs, env overrides per-file):**
  - `config/config.exs` — base: `config :flux_vale, Oban, repo: FluxVale.Repo, queues: [deployments: 10, reconciler: 1], plugins: [{Oban.Plugins.Cron, []}]`. Also `config :ash_oban, :pro?, false` (we use open-source Oban, not Pro).
  - `config/test.exs` — add `testing: :inline` (merged in). With no triggers/workers yet this is a no-op; `.3`/`.4` may switch to `:manual` when they add real workers that touch K8s.
  - `config/runtime.exs` — no prod override needed (base config suffices); prod tuning deferred to when workers exist.
- **Application:** Oban child built via `AshOban.config(ash_domains, oban_opts)` and placed **after** `FluxVale.Repo` (Oban needs the repo started first), before the K8s client / Endpoint. `AshOban.config/2` scans the domains for triggers and registers their cron schedules.
- **Formatter:** added `:ash_oban` to `.formatter.exs` import_deps. Styler re-sorted `config :ash_oban, :pro?, false` alphabetically (after `:ash_json_api`) and removed a displaced Phoenix boilerplate comment that the formatter kept pulling out of place.
- **Docs:** no worker-conventions section exists in `apps/platform/AGENTS.md` yet; deferred to `.3`/`.4` when workers/triggers land.
- **PR shape:** single infra-only PR — no behavior change, no worker/trigger code.

## Scope Boundaries

**In scope:** deps (oban + ash_oban) + migration + config + supervision + test config + formatter.
**Out of scope:** any trigger/worker implementation (`.3`/`.4`); queues beyond what's needed; actor persister (added when triggers need authorization).

## References

- Parent: `fluxvale-ozu`
- `.agent_notes/docs/04_job_queue.md`
- `apps/platform/lib/flux_vale/application.ex`, `apps/platform/config/config.exs`
- ash_oban setup: https://hexdocs.pm/ash_oban/getting-started-with-ash-oban.html

## Validation

- `mix deps.get` resolved Oban 2.23.0 + ash_oban 0.8.10; `mix compile --warnings-as-errors` clean.
- `mix test` — 573 tests, 0 failures (Oban + ash_oban in supervision tree, `testing: :inline`).
- `mix lint.ci` (format + credo) clean; `mix dialyzer` — 0 errors.
- `MIX_ENV=test mix coveralls.json` — 95.87%, no regression; quality-gate patch check clean.
- Oban migration applied cleanly to the test DB (creates `oban_jobs` table only; ash_oban needs no extra table).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-13
- **Merged via:** PR #280
- **Outcome:** Oban 2.23 + ash_oban 0.8.10 added (deps + migration + config + `AshOban.config/2` supervision wiring + inline test mode); infra-only enabler unblocking ozu.3/ozu.4, which can now declare triggers instead of hand-rolling workers.
