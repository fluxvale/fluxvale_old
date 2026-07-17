# FluxVale Monorepo — AI Navigation Guide

This is a monorepo containing the FluxVale platform — a PaaS (Platform as a Service) for running containerized applications. The project consists of a Phoenix backend API and a React frontend.

## Monorepo Structure

```
fluxvale/
├── apps/
│   ├── platform/          # Phoenix backend API (Elixir/Ash)
│   └── web/              # React frontend SPA (TypeScript/Vite)
├── infra/                 # Infrastructure (OpenTofu, Kubernetes, Helm)
│   ├── clusters/         # K8s cluster configs (kind, DigitalOcean)
│   ├── platform/         # Platform services (Traefik, cert-manager, FluxCD)
│   └── apps/             # App manifest templates for Deployer
├── .agents/skills/        # Agent skills shared across the team
│   └── quality-gate/      # Quality gate skill
├── .github/workflows/     # CI/CD configurations
├── .agent_notes/          # Project planning docs (symlinked)
├── CLAUDE.local.md        # Claude-specific notes (symlinked)
└── AGENTS.md              # This file — AI navigation guide
```

## App Structure Overview

### `apps/platform/` — Phoenix Backend

- **Framework**: Phoenix 1.8 with Ash Framework
- **Language**: Elixir
- **Purpose**: JSON API backend, authentication, database, business logic
- **Key Directories**:
  - `lib/flux_vale/` — Domain logic (Users, Tokens, Apps, etc.)
  - `lib/flux_vale_web/` — Web layer (controllers, LiveView, routers)
  - `priv/` — Database migrations, static assets, resource snapshots
- **Entry Point**: `mix phx.server` (port 4000)
- **AGENTS.md**: See `apps/platform/AGENTS.md` for detailed Phoenix/Elixir guidelines

### `apps/web/` — React Frontend

- **Framework**: React 19 + Vite 6
- **Language**: TypeScript 5.8
- **Purpose**: User-facing SPA with Authentik OIDC authentication
- **Key Directories**:
  - `src/api/` — API client, types, JSON:API helpers
  - `src/pages/` — Page components (Home, Login, Dashboard, etc.)
  - `src/components/` — Reusable UI components
  - `src/lib/` — Utilities (cn, query-client)
- **Entry Point**: `npm run dev` (port 3000)
- **AGENTS.md**: See `apps/web/AGENTS.md` for detailed React/Vite guidelines

### `infra/` — Infrastructure Layer

- **Tools**: OpenTofu, kubectl, Helm, FluxCD
- **Purpose**: K8s cluster provisioning, platform services, app deployment templates
- **Key Directories**:
  - `clusters/` — Cluster configs: `modules/` (reusable), `control-plane/`, `customer-apps/`
  - `helm/` — Helm values files (Traefik, cert-manager)
  - `flux/` — FluxCD GitOps configuration
  - `kubernetes/templates/` — K8s manifest templates (Deployment, Service, Ingress, etc.)
- **Entry Points**:
  - `make dev-cluster` — Create local kind cluster
  - `make destroy-cluster` — Tear down local cluster
  - `tofu apply` in `infra/opentofu/local/` — Direct cluster management
- **Tool Versions**: Managed via `mise.toml` (opentofu, kubectl, kind, helm, flux2)

## Cross-App Communication

### API Communication Flow

```
Browser → apps/web (React, :3000) → Vite proxy → apps/platform (Phoenix, :4000)
                              ↓
                    /api/* requests forwarded
```

- Web app runs on `localhost:3000`
- Phoenix API runs on `localhost:4000`
- Vite dev server proxies `/api/*` requests to Phoenix
- Production: Separate deployments with CORS or same-domain routing

### Type Generation Workflow

The frontend uses auto-generated types from the backend's OpenAPI spec. Generation is **offline** — it renders the spec from compiled Ash resources via `apps/platform/priv/scripts/dump_openapi.exs` (no running server or database required):

```bash
# Generate TypeScript types from the OpenAPI spec (offline)
cd apps/web && npm run generate-types
# Creates: src/api/types.ts
```

A CI job (`types-staleness` in `.github/workflows/openapi-diff.yml`) regenerates `types.ts` and fails if the committed file is stale — so any backend change to a public Ash attribute must regenerate `types.ts` in the same PR.

#### Regenerate from a clean build

**Always run `mix clean && mix compile` in `apps/platform` before `npm run generate-types`.** A stale `_build` can produce a `types.ts` that disagrees with CI (which builds from clean). The OpenAPI spec sweeps every resource reachable from the JSON:API router's domains (`Infrastructure`, `Catalog`); non-JSON:API resources (User, Token, Organization) appear as anonymous `""` schemas whose contents depend on enumeration order — which differs between a stale and a clean build. If you see a non-empty `types.ts` diff after adding a non-JSON:API resource, verify with a clean rebuild before committing.

#### Reachability pulls resources into the spec

To keep a new resource **out** of the OpenAPI spec, do **not** make it reachable from `Infrastructure`/`Catalog`. For example, adding a relationship from `User` (reachable via `Pod → user`) to a new non-JSON:API resource pulls that resource into the spec and triggers `types.ts` churn.

## Development Commands

### Platform (Phoenix)

```bash
cd apps/platform
mix deps.get          # Install dependencies
mix phx.server        # Start dev server (port 4000)
mix test              # Run tests
mix coveralls.json    # Run tests with coverage
mix lint.ci           # Run linting
```

### Web (React)

```bash
cd apps/web
npm install           # Install dependencies
npm run dev           # Start dev server (port 3000)
npm run test          # Run tests
npm run test:coverage # Run tests with coverage
npm run ci            # Full CI check (lint + format + typecheck + test + build)
npm run generate-types # Generate types from OpenAPI
```

## CI/CD Structure

The CI uses a hierarchical workflow pattern:

```
.github/workflows/
├── ci.yml              # Main orchestrator (detects changes, triggers jobs)
├── platform-ci.yml     # Platform-specific checks (test, coverage, dialyzer)
└── web-ci.yml          # Web-specific checks (lint, test, coverage, build)
```

- **Change Detection**: `dorny/paths-filter` detects which apps changed
- **Conditional Jobs**: CI only runs for apps with changes
- **CodeCov Integration**: Both apps upload coverage with flags (`platform`, `web`)

## Common Cross-App Patterns

### Adding a New API Endpoint

1. **Backend** (`apps/platform/`):
   - Add Ash resource action or controller
   - Update router if needed
   - Regenerate OpenAPI spec automatically

2. **Frontend** (`apps/web/`):
   - Run `npm run generate-types` to update types
   - Add API hook in appropriate feature directory
   - Create/update page components

### Authentication Flow (Authentik OIDC)

1. User clicks "Sign in with Authentik" on Login page (`web`)
2. Frontend redirects to Authentik via `/auth/user/authentik` (`platform`)
3. Authentik authenticates user and redirects back with authorization code
4. Phoenix handles callback at `/auth/user/authentik/callback`, exchanges code for tokens
5. Backend creates or updates user via OIDC claims, stores `user_id` in session
6. Backend redirects to frontend Dashboard
7. Frontend uses session cookie for subsequent API requests

#### Dev Mode (No Authentik Required)

Dev-login bypass is **opt-in** — set `VITE_AUTH_MODE=dev` in `apps/web/.env.local`. Without it, the app uses Authentik OIDC (the default).

1. Login page calls `POST /api/auth/dev-login` instead of OIDC redirect
2. Backend creates/finds `dev@fluxvale.com` user, sets session cookie
3. All subsequent API calls work identically to production

Dev-login is **opt-in** — set `VITE_AUTH_MODE=dev` in `apps/web/.env.local`. Without it, the app uses Authentik OIDC (the default).

## Navigating the Codebase

### When Working on Backend Features

- Start in `apps/platform/lib/flux_vale/` for domain logic
- Check `apps/platform/lib/flux_vale_web/` for web interfaces
- Reference `apps/platform/AGENTS.md` for Phoenix/Ash guidelines

### When Working on Frontend Features

- API layer: `apps/web/src/api/`
- Pages: `apps/web/src/pages/`
- Shared UI: `apps/web/src/components/`
- Reference `apps/web/AGENTS.md` for React/Vite guidelines

### When Adding Cross-Cutting Features

- Start with backend API design
- Update OpenAPI types for frontend
- Implement frontend consumption
- Add tests in both apps

### When Working on Infrastructure

- Ansible playbooks: `infra/ansible/` — Server provisioning, inventory, roles
- OpenTofu configs: `infra/opentofu/` — `local/` (kind dev cluster, no creds), `authentik/` (live `id.fluxvale.com`, remote R2 state + fnox creds), `modules/` (shared modules). See the `tofu-workflow` skill for the credential workflow + live-apply permission gate.
- Helm values: `infra/helm/` — Traefik, cert-manager, Authentik values files
- FluxCD configs: `infra/flux/` — GitOps configuration
- K8s templates: `infra/kubernetes/templates/` — K8s manifests the Deployer parameterizes
- Documentation: `docs/infra/` — Local DNS setup, server provisioning, troubleshooting guides
- Tool versions: Update `mise.toml` for all infra CLI tools
- CI: Changes to `**/*.tf` or `**/*.tfvars` trigger the `infra-ci` workflow
- **⚠️ Provider-skew rule:** when upgrading a service's Helm chart, bump its TF provider pin (`versions.tf`) to match the new server version in the same change. A stale provider vs. a newer server breaks `tofu plan` with JSON unmarshal errors (concrete case: authentik provider `2025.2.0` vs server `2026.5.2` — `token_expiry` schema change). If `tofu plan` fails with an HTTP unmarshal error on a `GET /api/v3/...`, suspect this first.

#### FluxCD HelmRelease Conventions

When writing HelmRelease manifests in `infra/flux/base/helm/`:

- **Chart name is bare**, not `<repo>/<chart>`. The `sourceRef` HelmRepository provides the repo; the `chart` field is just the chart name.
  - Correct: `chart: traefik`
  - Wrong: `chart: traefik/traefik`
- **Always set `spec.releaseName`** when adopting an existing manual Helm release. FluxCD defaults to `<namespace>-<metadata.name>`, which creates a duplicate release instead of adopting the original.
  - Correct: `releaseName: traefik` (matches the existing `helm install traefik ...`)
  - Wrong: omit `releaseName` (FluxCD creates `platform-traefik`)
- **HelmRepositories live in `flux-system`** namespace so all HelmReleases across namespaces can reference them.
- **Sensitive values use `valuesFrom`** with `kind: Secret` — never inline secrets in the HelmRelease `spec.values`.

#### Server Provisioning with Ansible

To provision a server (e.g., Netcup RS 2000 G12 running Debian):

1. **Install tools:**

   ```bash
   mise install
   ```

2. **Create your inventory:**

   ```bash
   cd infra/ansible
   cp inventory.example.yml inventory.yml
   # Edit inventory.yml with your server IP, hostname, and region
   ```

3. **Run the bootstrap playbook:**
   ```bash
   ansible-playbook -i inventory.yml playbooks/bootstrap.yml --limit <region>
   ```

See `docs/infra/server-provisioning.md` for the full guide.

#### SFTPGo operator runbook

The shared SFTPGo gateway (`infra/flux/base/sftpgo-gateway/`, fluxvale-vfz) and its REST API have three non-obvious behaviors. The working reference for all of them is `infra/kubernetes/sftpgo-gateway-poc/README.md` (a validated local-kind PoC).

**1. Checking Community vs Enterprise gating — verify in source, not the docs URL.**
`docs.sftpgo.com` now redirects into the `/enterprise/` tree (the sftpfs doc lives at `/enterprise/sftpfs/`), so the URL path is NOT a reliable gate signal. Check the source in `drakkan/sftpgo`: `internal/vfs/<name>fs.go` files licensed AGPLv3 with **no build-tag** are Community (compiled into the default image `ghcr.io/drakkan/sftpgo`). Features that ship a `<name>fs_disabled.go` pair (s3/gcs/azblob) are conditionally compiled; sftpfs has no such pair and IS Community.

**2. sftpfs-backed user via REST — provider `5`, password is a KMS object.**
`POST /api/v2/users` to create a gateway user that proxies to a sidecar. Two gotchas:
- `filesystem.provider` is an **int**: `0` local, `1` S3, `2` GCS, `3` Azure, `4` Crypted, **`5` SFTP**, `6` HTTP (enum in `sftpgo/sdk` `kms/filesystem.go`).
- `filesystem.sftpconfig.password` is a `kms.BaseSecret` **object** — `{"status":"Plain","payload":"..."}` — NOT a plain string. (`SecretStatus` is a string enum: `Plain` / `AES-256-GCM` / `Secretbox`; `Plain` means SFTPGo encrypts it on save.) The top-level user `password` IS a plain string — only the sftpfs password is an object. A `400 cannot unmarshal string into ...sftpconfig.password` means you passed a string here.

**3. Default-admin bootstrap needs a username+password env pair, not just the flag.**
`SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN=true` alone crash-loops with *"to create the default admin you need to set the env vars SFTPGO_DEFAULT_ADMIN_USERNAME and SFTPGO_DEFAULT_ADMIN_PASSWORD"*. Set all three together. (v2.7.4 has **no `sftpgo cli` subcommand** — admin/user provisioning is REST or the WebAdmin first-run page; the REST API needs a bearer token from `GET /api/v2/token` with basic admin auth.)

For prod, the admin is provisioned via a Secret (extend `infra/ansible/roles/fnox/defaults/main.yml` `fnox_platform_secrets`) — never commit a password. PoC-only bootstrap uses the env pair above.

## Architecture Decision Records

Key architectural decisions are documented in `.agent_notes/docs/`:

- `02_k8s_integration.md` — Kubernetes integration epic (cluster provisioning, GitOps, deployment pipeline)
- `04_job_queue.md` — Job queue design for background processing

Other docs:

- `00_scratchpad.md` — Design notes and scratchpad
- `01_ticket_overview.md` — Ticket tracking and planning
- `03_deployment.md` — Deployment strategies and considerations

## Quick Reference

| Task              | Platform             | Web                     | Infrastructure                  |
| ----------------- | -------------------- | ----------------------- | ------------------------------- |
| Install deps      | `mix deps.get`       | `npm install`           | `mise install`                  |
| Dev server        | `mix phx.server`     | `npm run dev`           | `make dev-cluster`              |
| Destroy dev stack | —                    | —                       | `make destroy-cluster`          |
| Tests             | `mix test`           | `npm run test`          | `tofu validate`                 |
| Coverage          | `MIX_ENV=test mix coveralls.json` | `npm run test:coverage` | —                               |
| Linting           | `mix lint.ci`        | `npm run lint`          | `tofu fmt -check` / `helm lint` |
| Type check        | Built into compiler  | `npm run typecheck`     | —                               |
| Build             | N/A (compiled)       | `npm run build`         | —                               |

## Important Notes

- **Always** run commands from the appropriate app directory (`apps/platform/` or `apps/web/`)
- **Never** install dependencies at the monorepo root level
- The backend does **not** need to be running to generate frontend types — `npm run generate-types` renders the spec offline from compiled Ash resources
- Both apps have their own `.gitignore`, linting configs, and CI workflows

### Platform coverage invocation

Platform coverage **must** be run as `MIX_ENV=test mix coveralls.json` from `apps/platform/`. A bare `mix coveralls.json` intermittently fails with "task coveralls.json could not be found" because the task is only registered in the test environment. Coverage totals also have ~0.1% run-to-run variance, so when comparing a branch against `main`, run both with the identical invocation.

#### Mix commands belong in `apps/platform`; the quality-gate script belongs at the repo root

There is **no `mix.exs` or `.formatter.exs` at the repo root**, so `mix format`, `mix lint.ci`, and `mix coveralls.json` **error** when run from the root. A failing command earlier in a `&&`-chain silently skips everything after it — so never blindly run `mix format && mix coveralls.json` from the root; run each `mix` command from `apps/platform`, and run coveralls **last** (after any `mix format`).

The Rust quality-gate script is the opposite: it reads its reports and baseline via **workspace-root-relative** paths (`apps/platform/cover/excoveralls.json`, `.coverage-baseline.json`), so it **must run from the repo root**:

```bash
# run coveralls from apps/platform, then the script from the repo root
cargo run --manifest-path .agents/skills/quality-gate/scripts/quality-gate/Cargo.toml
```

The script now **refuses to trust a stale platform report**: if `excoveralls.json` predates the newest `.ex`/`.exs` under `apps/platform/{lib,test}` (e.g. you edited source after running coveralls, or a chained `mix format && coveralls` short-circuited so coveralls never ran), the patch check prints `⚠️ stale coverage report` and the verdict is BLOCKED. Re-run coveralls from `apps/platform` and retry. The same guard applies to the **web** report: if `apps/web/coverage/coverage-final.json` predates the newest `.ts`/`.tsx` under `apps/web/src`, re-run `npm run test:coverage` from `apps/web`. Both guards only trigger when the diff actually contains source files for that app. This guards against a silent stale report producing a false "Patch: clean".

### Local test database

The platform test suite (`apps/platform`) needs PostgreSQL on `localhost:5432` with user/password `postgres`/`postgres` and database `flux_vale_test`. No dev `docker-compose.yml` ships it; start one with:

```bash
docker run -d --name fluxvale-test-pg \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=flux_vale_test -p 5432:5432 postgres:16-alpine
```

#### Never debug with `mix run -e` against `MIX_ENV=test`

`mix run -e` writes directly to the database, bypassing the ExUnit sandbox. Any data it inserts persists and collides with future test runs, producing spurious failures that look like real regressions. To probe database behavior, write a one-off test (which runs in a sandboxed transaction) or use `iex -S mix` with explicit transaction wrapping.

#### The test DB is shared across worktrees

All worktrees share the same `fluxvale-test-pg` container and the same `flux_vale_test` database. If one worktree's migrations diverge from another's (e.g., a branch adds a column that `main` doesn't have yet), tests in the other worktree will fail with schema errors (constraint violations, missing columns). If tests fail with unexpected schema errors after switching worktrees, reset the database:

```bash
cd apps/platform
MIX_ENV=test mix ecto.drop && MIX_ENV=test mix ecto.create && MIX_ENV=test mix ash.migrate
```

## Agent State Discipline

**Never assert the existence or absence of a PR, branch, or beads issue from memory.** In a long session, earlier turns fall out of context. Before answering "did we open a PR?" / "is there a branch for X?" / "let's start a PR", verify first and trust the tooling over memory:

```bash
gh pr list --state all --head <branch>     # or: gh pr list --author @me
git worktree list                          # active worktrees/branches
git branch -a                              # all branches
bd show <id>                               # beads issue + see its task doc
```

- **Record PR state durably.** The moment a PR is created, write its number/URL into the beads task doc's `Completion` block (e.g. `docs/beads/fluxvale-<id>.md`) so it survives context truncation. **Mark it `Status: Closed` immediately** (not "In Progress") — the PR number is known and merge is the expected outcome. This avoids a post-approval doc edit that re-triggers CI and blocks the merge (the fluxvale-422 friction). If the PR is later rejected, correct the doc then.
- **Drive to a merged PR, not green local gates.** After every fix-and-push, re-state the PR's state (pending CI / failing / green / merged) and the next step. Never end a turn on a raw CI-log dump without commentary and a plan. The work is not done until the PR is merged (or explicitly handed off for the engineer's merge).

## Live Server Execution Rule (Hard / Mandatory)

**You MUST ask for explicit user permission before executing any command that modifies a live server.**

This rule applies to any remote execution that changes state on a real server (production, staging, or any infrastructure not running on your local machine).

### What Requires Permission

- Running Ansible playbooks without `--check` against a remote host
- `tofu apply` or any infrastructure-as-code apply operation
- `kubectl apply`, `helm install/upgrade` against a non-local cluster
- Any SSH command that modifies files, installs software, or restarts services
- Any database migration or schema change on a remote database

### What Does NOT Require Permission

- **Dry-run / check mode** (`ansible-playbook --check`, `tofu plan`, `kubectl --dry-run`)
- **Read-only inspection** (`kubectl get`, `ssh ... cat`, `systemctl status`)
- **Local-only execution** (kind cluster, local Docker, localhost)

### The Permission Protocol

Before executing live, you must:

1. **Load the `live-server-testing` skill** if it is not already active.
2. **Present a clear summary** of what will change:
   - Which server(s) are affected
   - What commands will run
   - What the expected outcome is
   - What the rollback plan is
3. **Ask explicitly:** "Do I have permission to execute these changes on the live server?"
4. **Wait for explicit confirmation.** Do not proceed on assumptions, implied consent, or "go ahead" in a different context.
5. **If denied or unclear:** Stick to dry-run only and report the results.

### Why This Rule Exists

The `live-server-testing` skill covers _how_ to execute safely (check mode, backups, validation). This rule covers _whether_ you are allowed to execute at all. Both are mandatory.

**Violation example:** Running `ansible-playbook` without `--check` against a production server without asking first — even if the playbook is correct — is a policy violation because the user may have constraints you are unaware of (maintenance windows, other pending changes, observability concerns).

### Skill Mapping

| Situation                                     | Required Skill        | Triggers On                                                       |
| --------------------------------------------- | --------------------- | ----------------------------------------------------------------- |
| Starting any code/config task                 | `worktree-workflow` + `task-planning` | "start X", "work on Y", claiming a beads issue           |
| Task looks multi-layer / multi-PR             | `create-epic`         | Task spans >1 app or >3 separable layers; "break this up"         |
| Planning any work                             | `task-planning`       | After scope assessment; before implementation                     |
| Executing against a live server               | `live-server-testing` | Any remote state-changing command                                 |
| Committing / pushing / opening a PR           | `quality-gate`        | End of work session                                               |
| Engineer approves a PR for merge              | `pr-approval`         | "merge it", "ship it", "I approve" (explicit only)                |
| Keeping branches clean / merge authorization  | `branch-hygiene`      | Branch creation, merge decisions                                  |
| Reviewing a session for process/tooling gaps  | `session-retrospective` | After a PR merges or session wraps; "review the session for gaps", "what friction did we hit" |

If a task involves live server execution, `task-planning` should note it in the Decisions, and `live-server-testing` must be loaded before execution.

<!-- BEGIN BEADS INTEGRATION v:1 profile:minimal hash:7510c1e2 -->

## Beads Issue Tracker

This project uses **bd (beads)** for issue tracking. Run `bd prime` to see full workflow context and commands.

### Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work
bd close <id>         # Complete work
```

### Rules

- **Every unit of work MUST have a beads issue.** No exceptions. Create an issue before writing code.
- Use `bd` for ALL task tracking — do NOT use TodoWrite, TaskCreate, or markdown TODO lists
- Run `bd prime` for detailed command reference and session close protocol
- Use `bd remember` for persistent knowledge — do NOT use MEMORY.md files

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote. The `.beads/issues.jsonl` and `.beads/interactions.jsonl` files are auto-generated passive exports and are **gitignored** to prevent merge conflicts. See https://github.com/gastownhall/beads/blob/main/docs/SYNC_CONCEPTS.md for details and anti-patterns.

### New Engineer / Agent Onboarding

If you are joining this project for the first time, set up Beads before claiming any work:

```bash
# 1. Install the Beads CLI (one-time, system-wide)
curl -fsSL https://raw.githubusercontent.com/gastownhall/beads/main/scripts/install.sh | bash

# 2. Bootstrap the database from the git remote
# (Auto-clones issues, dependencies, and memories from refs/dolt/data)
bd bootstrap
```

After `bd bootstrap`, run `bd prime` to load project context, then `bd ready` to find available tasks.

**Note:** Dolt sync uses the same SSH transport as git. If you can `git push`, you can sync beads.

## Agent Skills

This repo includes agent skills in `.agents/skills/` that extend AI assistant capabilities with project-specific workflows.

### Available Skills

| Skill                    | Location                               | Purpose                                                                                                                                                                |
| ------------------------ | -------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **quality-gate**         | `.agents/skills/quality-gate/`         | Quality gate checklist: tests, coverage, linting, beads sync, docs verification                                                                                        |
| **branch-hygiene**       | `.agents/skills/branch-hygiene/`       | Prevents branch pollution and unauthorized merges                                                                                                                      |
| **pr-approval**          | `.agents/skills/pr-approval/`          | End-to-end PR approval and merge workflow                                                                                                                              |
| **task-planning**        | `.agents/skills/task-planning/`        | Enforces planning documents in `docs/beads/` before implementation starts                                                                                              |
| **create-epic**          | `.agents/skills/create-epic/`          | Creates beads epics with sub-tasks: epic + children, dependency wiring, all N+1 planning docs, and supersession                                                        |
| **ansible-provisioning** | `.agents/skills/ansible-provisioning/` | Server provisioning with Ansible: inventory setup, SSH verification, playbook execution                                                                                |
| **live-server-testing**  | `.agents/skills/live-server-testing/`  | Safety-first workflow for testing infrastructure against live servers                                                                                                  |
| **authentik-branding**   | `.agents/skills/authentik-branding/`   | Theming/branding the Authentik instance via Terraform: brand resource, the tofu credentials workflow, and the PatternFly CSS-variable accent technique                 |
| **tofu-workflow**        | `.agents/skills/tofu-workflow/`        | Running OpenTofu in the repo: the opentofu dirs, the fnox/Bitwarden credentials workflow for remote backends, the R2 state backend, and the live-apply permission gate |
| **worktree-workflow**    | `.agents/skills/worktree-workflow/`    | Always use git worktrees for task isolation — each task gets its own directory + branch, keeping main clean and enabling parallel work                                 |
| **session-retrospective** | `.agents/skills/session-retrospective/` | Post-session friction review — scans a just-finished session for process/tooling gaps, buckets each by fix-layer (skill/AGENTS.md/CI/code), and files beads issues for durable fixes |

### Installing Skills

To make skills available to your agent, symlink them into your local skills directory:

```bash
# For Claude Code / Claude Desktop
make setup-agent-skills

# For other agent frameworks, copy or link to their skill path
```

Once installed, the skill activates automatically when you ask to commit, push, or finish work.

### Skill Philosophy

Skills are **code-reviewed, versioned, and shared** just like any other project asset. If you improve a skill:

1. Edit the skill in `.agents/skills/<name>/`
2. Commit the change alongside the work that required the skill update
3. Other engineers get the improved workflow on next pull

## Starting Work

**Before writing any code**, ensure the work is properly tracked and isolated.

1. **Find or create a beads issue** - Every unit of work MUST have a beads issue. No exceptions.
   - `bd ready` to see available work
   - `bd update <id> --claim` to claim an existing issue
   - `bd create --title "..." --priority P0` if no issue exists
2. **Assess scope** — if the work spans multiple independent deliverables (e.g. a data model vs. a UI vs. a seed), each shippable as its own PR, propose splitting it into an epic with the `create-epic` skill and **stop for confirmation** before planning further. Relatedness is a reason to sequence PRs, not to bundle them. See `task-planning` Step 0a.
3. **Create a worktree off `origin/main`** — never do task work in the main working copy. Use the beads ID plus a short description:
   ```bash
   git fetch origin
   git worktree add ../fluxvale-<id> -b <id>-<short-description> origin/main
   cd ../fluxvale-<id>
   ```
   This keeps `main` clean (always at `origin/main`) and lets another agent work in parallel. See the `worktree-workflow` skill. The only exception is a truly trivial one-line edit.
4. **Create the beads task doc** in `docs/beads/` **inside the worktree**, before implementation:
   - `docs/beads/fluxvale-<id>.md` for standalone tasks
   - `docs/beads/fluxvale-<epic>/fluxvale-<id>.md` for tasks within an epic (e.g. `docs/beads/fluxvale-bz4/fluxvale-bz4.4.md`)

   The doc should capture: goal, context, decisions, and references.
   **Epic docs**: an epic also gets its own doc at `docs/beads/fluxvale-<epic>.md` (alongside its child-doc directory). When creating an epic, create all N+1 docs upfront — one epic doc plus one per child. Use the `create-epic` skill.
5. **Get an explicit go-signal before coding.** Showing the plan or answering a design question is **not** approval — wait for an unambiguous "begin" / "start coding" / "plan approved". See `task-planning` Step 4.
6. **Start coding** — in the worktree.

## Session Completion

**When ending a work session**, you MUST complete ALL steps below. Work is NOT complete until **CI checks pass on the PR**.

**MANDATORY WORKFLOW:**

1. **Run the quality gate** (if code changed) - The quality gate skill enforces:
   - **Branch safety** — never commit to `main`; always use feature branches
   - Quality gates (compile, lint, dialyzer, tests, typecheck, build)
   - Coverage comparison against `main` (zero tolerance for any drop)
   - Beads issue status sync
   - Documentation sync verification (AGENTS.md + beads task docs in `docs/beads/`)
   - **Automatic push & PR** — when all gates pass, push and create PR without asking
2. **File issues for remaining work** - Create issues for anything that needs follow-up
3. **Update issue status** - Close finished work, update in-progress items
4. **PUSH TO REMOTE** — Automatically when all gates pass:
   ```bash
   git push -u origin $(git branch --show-current)
   git status  # MUST show "up to date with origin"
   ```
5. **Create PR** — Automatically when all gates pass:
   ```bash
   gh pr create --title "..." --body-file - <<'EOF'
   ...
   EOF
   ```
6. **Wait for CI checks** — Poll until all GitHub Actions checks pass:
   ```bash
   gh pr checks $(gh pr view --json number --jq '.number') --watch
   ```
   If checks fail, fix locally, commit, push, and wait again.
7. **Clean up** - Clear stashes, prune remote branches
8. **Verify** - All changes committed AND pushed AND CI passed
9. **Hand off** - Inform the engineer that all checks passed and the work is ready for their review
10. **Offer a session retrospective** - If this was the session's final piece of work, offer to run the `session-retrospective` skill to capture friction while it's fresh ("Want a quick retro on this session's friction?"). This is an offer, not a gate — skip if the engineer declines or if work continues into the next task.

**CRITICAL RULES:**

- **Never commit to `main`** — always create a feature branch
- **Work is NOT ready for review until CI checks pass** — the quality gate catches local issues; CI catches environment-specific issues
- NEVER stop before pushing - that leaves work stranded locally
- NEVER say "ready to push when you are" - YOU must push
- NEVER hand off until CI checks have passed
- The engineer will explicitly tell you when the task is accomplished — "done" means "ready for your review"
- If push fails, resolve and retry until it succeeds
<!-- END BEADS INTEGRATION -->
