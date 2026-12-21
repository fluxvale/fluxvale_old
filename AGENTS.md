# FluxVale Monorepo — AI Navigation Guide

## FluxVale workflow

Follow the [application profile](https://github.com/fluxvale/.github/blob/5724bb093bc4bf8816b74e98d28f25e6892cd69f/docs/workflow.md). Keep project-specific
checks and review requirements in force.

- Start with an issue and a unique sibling worktree from fresh `origin/main`.
  Leave other worktrees alone and stage intended paths explicitly.
- Run `mise install` and `mise x -- just check` from the root. Use
  `mise x -- just` to list commands. Report failed or unavailable checks.
- Open a focused draft PR with a Conventional Commit title. Use `Closes #N`
  for completed work or `Refs #N` for partial work. Include evidence and
  update relevant decisions, knowledge and release notes.
- Get independent review of substantive changes. Resolve blockers and
  threads, track deferred findings and verify CI on the latest revision.
  Maintainers approve changes to agent instructions, CI and trust boundaries.
- Squash merge through a PR when authorized. Verify the merge on main
  before cleaning up your worktree and branch.

Use the legacy development and test dependencies from the Makefile. Verify generated types when changing the API. Keep legacy operations isolated from current services.

This is a monorepo containing the FluxVale platform — a PaaS (Platform as a Service) for running containerized applications. The project consists of a Phoenix backend API and a React frontend.

## Monorepo Structure

```
fluxvale/
├── apps/
│   ├── platform/          # Phoenix backend API (Elixir/Ash)
│   └── web/               # React frontend SPA (TypeScript/Vite)
├── infra/                 # Infrastructure (OpenTofu, Ansible, FluxCD, Helm)
│   ├── ansible/           # Server provisioning (roles, inventory, playbooks)
│   ├── authentik/         # Authentik branding/config (Terraform)
│   ├── flux/              # FluxCD GitOps (base/, staging/, production/)
│   ├── helm/              # Reference values for hand-installed releases
│   ├── kubernetes/        # K8s manifests (certs, identity) + Deployer templates
│   ├── opentofu/          # IaC (local kind dev cluster, authentik, modules)
│   └── secrets/           # fnox/Bitwarden secret mappings
├── docs/                  # Durable knowledge (infra runbooks; archived beads records)
├── bruno/                 # API smoke-test collections
├── .agents/skills/        # Agent skills shared across the team
├── .github/workflows/     # CI/CD configurations
└── AGENTS.md              # This file — AI navigation guide
└── AGENTS.md              # This file — AI navigation guide
```

## App Structure Overview

### `apps/platform/` — Phoenix Backend

- **Framework**: Phoenix 1.8 with Ash Framework
- **Language**: Elixir
- **Purpose**: JSON API backend, authentication, database, business logic
- **Key Directories**:
  - `lib/flux_vale/domains/` — Ash domains: `accounts`, `billing`, `catalog`, `identity`, `infrastructure`
  - `lib/flux_vale/clients/` — External clients: `k8s` (Kubernetes), `sftp_go` (SFTPGo REST)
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

- **Tools**: OpenTofu, kubectl, Helm, FluxCD, Ansible
- **Purpose**: K8s cluster provisioning, platform services, app deployment templates
- **Key Directories** (under `infra/`):
  - `ansible/` — Server provisioning (roles, inventory, playbooks)
  - `opentofu/` — IaC: `local/` (kind dev cluster), `authentik/`, `modules/`
  - `helm/` — Reference values for hand-installed releases (Traefik, cert-manager)
  - `flux/` — FluxCD GitOps configuration — the only Flux-synced path (see sync-coverage table below)
  - `kubernetes/templates/` — K8s manifest templates the Deployer parameterizes (Deployment, Service, Ingress, etc.)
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

**Always run `mix clean && mix compile` in `apps/platform` before `npm run generate-types`.** A stale `_build` produces a `types.ts` that disagrees with CI (which builds from clean): the spec sweeps every resource reachable from the JSON:API router's domains (`Infrastructure`, `Catalog`), and non-JSON:API resources (User, Token, Organization) appear as anonymous `""` schemas whose contents depend on enumeration order. If you see a non-empty `types.ts` diff after adding a non-JSON:API resource, verify with a clean rebuild before committing.

#### Reachability pulls resources into the spec

To keep a new resource **out** of the spec, do **not** make it reachable from `Infrastructure`/`Catalog` — e.g. adding a relationship from `User` (reachable via `Pod → user`) to a new non-JSON:API resource pulls that resource in and triggers `types.ts` churn.

## Development Commands

See the [Quick Reference](#quick-reference) table below for per-app commands (Platform, Web, Infrastructure). Always run from the appropriate app directory — never install deps at the monorepo root.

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

### GitHub Actions automation gotchas

Two GitHub-token scoping behaviors that have bitten sessions and are not obvious from the docs:

- **Workflow-file PRs can't be self-merged without the `workflow` scope.** The default agent `gh` token is an OAuth token scoped `admin:public_key, gist, read:org, repo` — **no `workflow`**. Any PR that modifies `.github/workflows/**` cannot be merged by that token: `gh pr merge` fails with *"base branch policy prohibits the merge"* and `--auto` fails with *"... without workflow scope"*. `gh auth status` confirms the missing scope. **Remedy:** refresh the token (`gh auth refresh -h github.com -s workflow`) and retry, or hand off to the engineer for a UI merge (their browser session has full scope). Don't poll `--auto` — it can't be enabled. (Concrete case: PR #329, fluxvale-64o.8.)
- **Inlining images/video into PR bodies needs a PAT, not `GITHUB_TOKEN`.** The undocumented `POST https://uploads.github.com/user-attachments/assets` endpoint (the browser drag-and-drop path for issue/PR attachments) **rejects installation tokens** — the default `secrets.GITHUB_TOKEN` gets `HTTP 404 "Not Found"`. It requires a **user-scoped token** (PAT or OAuth) and returns `201 {"url": ...}`. So any automation that inlines screenshots/videos into PR descriptions/bodies needs a PAT secret (e.g. `SCREENSHOTS_TOKEN`), not the default token. Artifact upload (`actions/upload-artifact`) is unaffected and works with `GITHUB_TOKEN`. (Concrete case: PR #329, fluxvale-64o.8, shipped artifact-only because of this.)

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

Dev-login bypass is **opt-in** — set `VITE_AUTH_MODE=dev` in `apps/web/.env.local`. Without it, the app uses Authentik OIDC (the default). In dev mode, the login page calls `POST /api/auth/dev-login`, the backend creates/finds `dev@fluxvale.com` and sets a session cookie, and all subsequent API calls work identically to production.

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
- Documentation: `docs/infra/` — Local DNS setup, server provisioning, troubleshooting guides; `docs/infra/sftpgo-operator.md` — SFTPGo runbook (edition gating, sftpfs REST shape, admin bootstrap)
- Tool versions: Update `mise.toml` for all infra CLI tools
- CI: Changes to `**/*.tf` or `**/*.tfvars` trigger the `infra-ci` workflow
- **⚠️ Provider-skew rule:** when upgrading a service's Helm chart, bump its TF provider pin (`versions.tf`) to match the new server version in the same change. A stale provider vs. a newer server breaks `tofu plan` with JSON unmarshal errors (concrete case: authentik provider `2025.2.0` vs server `2026.5.2` — `token_expiry` schema change). If `tofu plan` fails with an HTTP unmarshal error on a `GET /api/v3/...`, suspect this first.

#### FluxCD HelmRelease Conventions

When writing HelmRelease manifests in `infra/flux/base/helm/`:

- **Chart name is bare** (`chart: traefik`, not `chart: traefik/traefik`) — the `sourceRef` HelmRepository provides the repo.
- **Always set `spec.releaseName`** when adopting an existing manual release (`releaseName: traefik`, not the default `<namespace>-<metadata.name>`).
- **HelmRepositories live in `flux-system`** so all HelmReleases across namespaces can reference them.
- **Secrets use `valuesFrom: kind: Secret`** — never inline in `spec.values`.
- **`infra/flux/base/` is final** — there is no kustomize overlay layer. `staging/` and `production/` are standalone namespace-scoped resources (their `kustomization.yaml` sets `namespace:` directly), NOT patches over `base/`. So a `base/` manifest is the final manifest; it cannot rely on an overlay injecting fields later. Put env-spanning config (e.g. Traefik middlewares) directly in `base/`, scoped to the namespace the resource lands in — see `infra/flux/base/apps/*-middleware.yaml` and `infra/flux/base/sftpgo-gateway/middlewares.yaml`. (The Traefik HelmRelease has no global `web`→`websecure` redirect, so a route that omits `redirect-https` ships plaintext.)

#### Flux sync coverage (what auto-applies vs what doesn't)

Flux's root `GitRepository` only watches `infra/flux/**`. Manifests under other `infra/` paths are **not** reconciled by Flux — a merge is necessary but not sufficient for those, and a separate manual `kubectl apply` (or Ansible run) is required after merge to land the change on the cluster.

| Path | Flux-synced? | Notes |
|------|--------------|-------|
| `infra/flux/base/apps/**` | ✅ | Base app manifests (referenced by staging/production overlays) |
| `infra/flux/base/helm/**` | ✅ | HelmRelease CRs (cert-manager, traefik, reflector, sftpgo, authentik) |
| `infra/flux/base/sftpgo-gateway/**` | ✅ | Shared SFTP gateway (vfz.7/.8) |
| `infra/flux/staging/**` | ✅ | Staging overlay (`namespace.yaml`, `ingressroute.yaml`, `certificate.yaml`, kustomize patches) |
| `infra/flux/production/**` | ✅ | Production overlay |
| `infra/flux/image-automation/**`, `infra/flux/rbac/**` | ✅ | Image policies + Flux RBAC |
| `infra/kubernetes/cert-manager/**` | ❌ | **Certificate / Issuer CRDs are NOT Flux-managed.** The Flux HelmRelease at `infra/flux/base/helm/cert-manager-helmrelease.yaml` only installs the cert-manager controller — the Certificate CRDs at `certificate-{staging,production,test}.yaml` and `clusterissuer-*.yaml` require manual `kubectl apply -f infra/kubernetes/cert-manager/`. (Concrete case: PR #316's `letsencrypt-staging → letsencrypt-production` issuer swap in `certificate-staging.yaml` had to be live-applied manually — Flux didn't pick it up post-merge.) |
| `infra/kubernetes/ingress-routes/**`, `infra/kubernetes/templates/**` | ❌ | Standalone test IngressRoutes + deployer templates (rendered by the Deployer, not Flux) |
| `infra/helm/**` | ❌ | Reference values for hand-installed releases; the actual Helm releases are managed via HelmRelease CRs in `infra/flux/base/helm/` |
| `infra/ansible/**` | ❌ | Server-level config (SSH, UFW, packages) — applied via `ansible-playbook`, not Flux |

CI's `lint-k8s` job (`.github/workflows/infra-ci.yml`) validates YAML syntax + `kubectl kustomize` for both Flux-managed and non-managed paths, but CI does NOT apply anything to a cluster — applying is a separate post-merge step (and a live-server operation requiring permission per the Live Server Execution Rule).

#### Server Provisioning with Ansible

See the `ansible-provisioning` skill for the end-to-end workflow (inventory setup, SSH verification, playbook execution) and `docs/infra/server-provisioning.md` for the full guide.

#### Netcup SSH access (post-vfz.8)

The Netcup staging server (`nuremberg-01`, `159.195.151.119`) relocated its SSH daemon off port 22 in `fluxvale-vfz.8` (PR #304) to free `:22` for the SFTPGo gateway. **SSH is on port 22222, not 22.**

- **Port 22 = SFTPGo** (banner `SSH-2.0-SFTPGo_2.7.4`); connecting here as `root` will get an auth prompt from SFTPGo, not the OS.
- **Port 22222 = OpenSSH** (the real SSH daemon; banner `SSH-2.0-OpenSSH_10.0p2 Debian-...`). This is the port for all admin access.
- **fail2ban is active on 22222** with `maxretry=3 bantime=3600` (1h). Each failed auth attempt — including `Host key verification failed` from `BatchMode=yes` before the host key is trusted — counts toward the limit. Three strikes → 1h IP block.
- **Bootstrap the host key BEFORE any auth attempt:**
  ```bash
  ssh-keyscan -p 22222 159.195.151.119 >> ~/.ssh/known_hosts
  ssh -p 22222 root@159.195.151.119
  ```
  Do NOT use `BatchMode=yes` for the first connection from a new machine — its failure path is indistinguishable from an auth failure from fail2ban's perspective.
- **Recovery from a fail2ban lockout:** wait out the 1h bantime, or have the engineer run `fail2ban-client unban <your-ip>` from an existing session. Keep one existing session open at all times during live work (per the `live-server-testing` skill).
- **Source of truth for future port changes:** `infra/ansible/roles/ssh/defaults/main.yml:ssh_port`, `infra/ansible/roles/fail2ban/defaults/main.yml:fail2ban_ssh_port`, and `infra/ansible/roles/ufw/defaults/main.yml` (the port whitelist). If the port moves again, those defaults move first; check them before assuming the value here is current.

#### Infra live-apply patterns (lessons from vfz.8)

Non-obvious behaviors that cost real time during the vfz.8 staging apply (PR #304). Follow these when running Ansible / exposing services on the live cluster.

- **Adding a platform Secret is a two-file edit.** Both `infra/ansible/roles/fnox/defaults/main.yml` (the Secret spec: name, namespace, profile, fnox_key, k8s_key) AND `infra/secrets/fnox.toml` (the Bitwarden key mapping under the right `[profiles.<name>.secrets]` section) must be updated. One without the other is a silent gap — `fnox get` returns nothing and the Secret never materializes. The vfz.8 session shipped the defaults entry but missed the toml mapping; only live testing caught it.
- **`*.fluxvale.app` is Cloudflare-proxied (orange cloud) — HTTP/HTTPS only.** Non-HTTP services (SFTP on :22, custom TCP) are unreachable via the hostname because Cloudflare's proxy doesn't pass them. Plan a **DNS-only (grey cloud) A record** pointing directly at the server IP (`159.195.151.119`) when exposing non-HTTP ports. The vfz.8 SFTP gateway works via direct IP but `sftp.fluxvale.app` is blocked by the proxy.
- **Use `--forks 1` against nuremberg-01.** Default Ansible `forks: 5` opens parallel SSH connections that trip sshd's `srclimit_penalise` + UFW's `limit` rule, producing transient `Connection refused` / `Connection closed` failures. Pass `--forks 1` on the CLI or set `forks: 1` in `infra/ansible/ansible.cfg` for runs against the Netcup server.
- **The `ssh` role's `restart sshd` handler hangs when the role changes the SSH port.** Ansible's connection drops when sshd restarts on the new port, and it can't reconnect on the now-dead old port. For a port-relocation run: (a) manually add a UFW `allow` rule for the NEW port first (otherwise the restart locks you out); (b) run the ssh role (the config task lands; the handler will hang/fail — accept it); (c) manually `systemctl restart sshd` from the interactive session; (d) test SSH on the new port from a fresh terminal; (e) update `inventory.yml` `ansible_port`. The live-server-testing skill's safety rules (keep an existing session open, test a NEW connection, console access on standby) all apply.
- **Before building an initContainer around a CLI subcommand, verify the command exists in upstream source.** The vfz.8 session shipped a CrashLoopBackOff because vfz.7's doc aspirationally recommended `sftpgo gen host_keys` — a command that doesn't exist (`internal/cmd/gen.go` registers no subcommands). For third-party CLIs, grep the upstream source's command-registration files (e.g. `internal/cmd/*.go` for Go/cobra CLIs) before writing an initContainer that invokes a subcommand.

## Architecture & Decision Records

Key architectural decisions live in `docs/infra/architecture.md` (system overview) and the per-topic runbooks alongside it (`docs/infra/*.md`). Historical task-level records from the beads era are archived read-only under `docs/archive/beads/` — context for old work, not living docs.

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

### Local test database

Platform tests need a local PostgreSQL — see `apps/platform/AGENTS.md` (`Local Test Database` under Test guidelines) for the `docker run` command and the **never debug with `mix run -e` against `MIX_ENV=test`** rule. Note: the `flux_vale_test` database is shared across all worktrees, so migration divergence between branches causes spurious schema errors.

## Agent State Discipline

**Never assert the existence or absence of a PR, branch, or issue from memory** — in a long session, earlier turns fall out of context. Verify first and trust the tooling:

```bash
gh pr list --state all --head <branch>     # or: gh pr list --author @me
git worktree list                          # active worktrees/branches
git branch -a                              # all branches
gh issue view <N>                          # issue state + plan thread
```

- **Record PR state durably.** The moment a PR is created, comment its URL on the issue and move the board card to **In Review** — this survives context truncation and keeps the board truthful. The PR body's closing keyword (`Fixes #N`) closes the issue on merge; for a multi-PR issue, link the PR in a comment instead (no closing keyword) and keep the issue open.
- **Drive to a merged PR, not green local gates.** After every fix-and-push, re-state the PR's state (pending CI / failing / green / merged) and the next step. Never end a turn on a raw CI-log dump. Work is not done until the PR is merged (or explicitly handed off for the engineer's merge).

## Live Server Execution Rule (Hard / Mandatory)

**Ask explicit user permission before any command that modifies a live (non-local) server.** This covers `tofu apply`, `kubectl apply` / `helm install|upgrade` against a non-local cluster, Ansible without `--check` against a remote host, any SSH command that mutates state, and remote DB migrations. Dry-runs (`--check`, `tofu plan`, `kubectl --dry-run`), read-only inspection, and local-only execution (kind cluster, localhost) do **not** require permission.

The `live-server-testing` skill covers _how_ to execute safely (check mode, backups, validation); this rule covers _whether_ you may execute at all. Both are mandatory — load the skill before any live operation.

### Skill Mapping

| Situation                                     | Required Skill        | Triggers On                                                       |
| --------------------------------------------- | --------------------- | ----------------------------------------------------------------- |
| Starting any code/config task                 | `worktree-workflow` + `task-planning` | "start X", "work on Y", claiming a GitHub issue           |
| Task looks multi-layer / multi-PR             | `create-epic`         | Task spans >1 app or >3 separable layers; "break this up"         |
| Planning any work                             | `task-planning`       | After scope assessment; before implementation                     |
| Executing against a live server               | `live-server-testing` | Any remote state-changing command                                 |
| Committing / pushing / opening a PR           | `quality-gate`        | End of work session                                               |
| Engineer approves a PR for merge              | `pr-approval`         | "merge it", "ship it", "I approve" (explicit only)                |
| Keeping branches clean / merge authorization  | `branch-hygiene`      | Branch creation, merge decisions                                  |
| Reviewing a session for process/tooling gaps  | `session-retrospective` | After a PR merges or session wraps; "review the session for gaps", "what friction did we hit" |

If a task involves live server execution, `task-planning` should note it in the Decisions, and `live-server-testing` must be loaded before execution.

## Issue Tracking — GitHub Issues + Projects

This project uses **GitHub Issues** for all task tracking and the **FluxVale Projects board** (https://github.com/orgs/fluxvale/projects/1) as the at-a-glance view. Everything runs through `gh`, which is already installed and authenticated.

### Quick Reference

```bash
gh issue list --repo fluxvale/fluxvale --state open    # find available work (add --label p1)
gh issue view <N>                                      # issue details + plan comment thread
gh issue create --title "..." --body-file <file>       # file new work (add --label p0..p3)
gh issue comment <N> --body "..."                      # update the thread
gh issue close <N>                                     # complete work (usually automatic — see below)
gh project item-list 1 --owner fluxvale --limit 100    # board state (default limit is 30!)
gh project item-edit --id <item> --project-id <proj> \
  --field-id <field> --single-select-option-id <opt>   # move a card
```

### Rules

- **Every unit of work MUST have a GitHub issue.** No exceptions. Create the issue before writing code.
- **PRs close their issue automatically** — put `Fixes #N` in the PR body. For a multi-PR issue, link the PR in a comment instead (no closing keyword) and close manually when the final PR lands.
- **Plans live on the issue thread** (a plan comment), not in repo files — see the `task-planning` skill. `docs/` holds durable knowledge only; historical beads-era task records are archived at `docs/archive/beads/`.
- Do NOT use TodoWrite, TaskCreate, or markdown TODO lists for project tracking — the issue thread is the single source.
- Persistent knowledge (things true regardless of task) belongs in `docs/` or the relevant `AGENTS.md`, not in issue threads or MEMORY.md files.

### Board workflow (https://github.com/orgs/fluxvale/projects/1)

Columns: **Backlog → In Progress → In Review → Done**.

| Card move | When |
| --- | --- |
| → In Progress | An agent claims the issue and starts work |
| → In Review | PR is open with CI green — this column is the engineer's merge queue |
| → Done | PR merged (issue auto-closed via `Fixes #N`) |

**No deploy column:** merges auto-deploy to staging + production via Flux image automation; deployment is not a human-gated state.

### Projects API gotchas (hard-won — #378)

- **`gh project item-list` paginates at 30** — pass `--limit 100` for a full board read; a bare call silently truncates.
- **Read-after-write lag:** `item-add` / `item-edit` return success before `item-list` reflects it (~seconds). Don't "verify" a write with an immediate count read.
- **Board administration has no `gh` subcommands** — creating views, renaming field options, linking the repo to the project require raw GraphQL. Reference snippets (introspect payload types before use; `color` and `description` are **required** on single-select option inputs; pass **all** options on rename — omitted ones are dropped):
  ```graphql
  mutation { updateProjectV2Field(input: {fieldId: "PVTSSF_…", singleSelectOptions: [
    {id: "opt1", name: "Backlog", color: GRAY, description: ""},
    {name: "In Review", color: YELLOW, description: "PR open — awaiting engineer"}]})
    { projectV2Field { ... on ProjectV2SingleSelectField { options { id name } } } } }

  mutation { createProjectV2View(input: {projectId: "PVT_…", name: "Board", layout: BOARD_LAYOUT})
    { projectV2View { id name } } }
  ```
- **Never pass bodies inline to `gh` commands** — always `--body-file` with a quoted heredoc (full rule + evidence: `quality-gate` Step 8b).

### Labels

- `p0`–`p3` — priority, descending
- `epic` — tracking issue spanning multiple sub-tasks
- `process` — workflow/tooling change

## Agent Skills

Agent skills live in `.agents/skills/` — they are injected automatically into the agent's context at runtime (see the `<available_skills>` block), so you don't need to memorize the list. Match the situation to the skill name; the [Skill Mapping](#skill-mapping) table below is the routing table.

### Installing Skills

```bash
make setup-agent-skills   # Claude Code / Claude Desktop
# Other agents: copy or symlink `.agents/skills/<name>/` into the agent's skill path
```

### Skill Philosophy

Skills are **code-reviewed, versioned, and shared** just like any other project asset. To improve one, edit it in `.agents/skills/<name>/`, commit the change alongside the work that required it, and other engineers get the improved workflow on next pull.

## Starting Work

**Before writing any code**, ensure the work is properly tracked and isolated.
The detailed playbook lives in the skills; this is the short version:

1. **Find or create a GitHub issue** — `gh issue list`, `gh issue edit <N> --add-assignee @me`,
   or `gh issue create`. Move the board card to **In Progress**.
2. **Assess scope** — if the work spans multiple independent deliverables, each
   shippable as its own PR, use the `create-epic` skill and **stop for confirmation**
   before planning further.
3. **Create a worktree off `origin/main`** — see the `worktree-workflow` skill.
   The only exception is a truly trivial one-line edit.
4. **Post the plan as a comment on the issue** before implementation — see the
   `task-planning` skill for the plan-comment structure.
5. **Get an explicit go-signal before coding** — showing the plan is not approval.
   See `task-planning` Step 4.
6. **Start coding** — in the worktree.

## Session Completion

**When ending a work session**, run the `quality-gate` skill — it enforces the
full pre-commit/pre-PR workflow (branch safety, quality gates, coverage
comparison, issue state sync, docs sync, push, PR, wait for CI, automated review,
engineer handoff).

Work is **not done until CI passes on the PR and the engineer has reviewed it**.
At the end of the session, offer to run the `session-retrospective` skill to
capture friction while it's fresh.
