# beads Task: fluxvale-cgu — Integrate fnox for secrets management

## Goal
Integrate fnox (with Bitwarden Secrets Manager provider) as the platform's secrets manager for infrastructure secrets. Secrets are stored in Bitwarden and retrieved via the fnox CLI during Ansible bootstrap and by Phoenix at runtime.

## Context
FluxVale is provisioning a bare-metal k3s cluster on Netcup RS 2000 G12. Currently, secrets are managed ad-hoc:

- **Ansible Vault** stores the Cloudflare API token (for cert-manager DNS-01) in `infra/ansible/group_vars/all/vault.yml`
- **Phoenix runtime secrets** (`DATABASE_URL`, `SECRET_KEY_BASE`) are loaded from environment variables
- **PostgreSQL credentials** and **Grafana Cloud API keys** are not yet implemented but will be needed soon

fnox is a CLI-based secrets manager that supports multiple providers including Bitwarden Secrets Manager. Using Bitwarden as the backing store gives us audit logging, rotation, sharing, and keeps business secrets separate from personal password managers.

**Self-hosted Vaultwarden is explicitly excluded as a future secrets store.** It would create a circular dependency (Vaultwarden depends on the platform to run, but the platform depends on Vaultwarden for secrets). If we self-host a password manager in the future, it will be offered as a customer app in the catalog, not as the platform's own secrets backend.

## Decisions

### Scope

- **IN scope:**
  - fnox + Bitwarden Secrets Manager integration for platform infrastructure secrets
  - Ansible bootstrap wiring to install fnox and configure Bitwarden access
  - Phoenix runtime configuration to load secrets from fnox/Bitwarden
  - `fnox.toml` configuration file defining secret references

- **OUT of scope (for this task):**
  - Customer env_vars encryption (separate task, post-launch)
  - Self-hosted Vaultwarden (future dogfood customer app, not the secrets store)
  - Full audit logging dashboard (use Bitwarden native audit for now)

### Architecture

1. **Bitwarden Secrets Manager as the Source of Truth**
   - All platform secrets live in a dedicated Bitwarden Secrets Manager project (e.g., `FluxVale Platform`)
   - Secrets are managed via the Bitwarden web UI/CLI and are never stored in plaintext in the repo
   - The `fnox.toml` file in git contains only **references** to Bitwarden secrets, not secret values
   - **Provider**: fnox uses the `bitwarden-sm` provider (Bitwarden Secrets Manager API), not `bitwarden` (password vault)

2. **fnox as the Interface Layer**
   - fnox is a **CLI tool** (not a server). It reads `fnox.toml` and fetches secrets from Bitwarden Secrets Manager via the `bws` CLI
   - Install fnox CLI on the Netcup server during Ansible bootstrap
   - Use `fnox get <secret_name>` in Ansible tasks to retrieve and create K8s Secrets
   - Phoenix can shell out to `fnox get` at startup

3. **fnox.toml Structure**
   ```toml
   [providers]
   bw = { type = "bitwarden-sm", organization = "fluxvale-org-id" }

   [secrets]
   CLOUDFLARE_API_TOKEN = { provider = "bw", value = "cloudflare-api-token" }
   SECRET_KEY_BASE = { provider = "bw", value = "phoenix-secret-key-base" }
   DATABASE_URL = { provider = "bw", value = "phoenix-database-url" }
   GRAFANA_CLOUD_API_KEY = { provider = "bw", value = "grafana-cloud-api-key" }
   ```

4. **Bootstrap Flow**
   1. Ansible installs `fnox` and `bws` (Bitwarden Secrets Manager CLI) on the Netcup server
   2. Ansible configures the Bitwarden **machine account access token** (see open question below)
   3. Ansible runs `fnox get CLOUDFLARE_API_TOKEN` to create the `cloudflare-api-token` K8s Secret in the `platform` namespace
   4. Phoenix pod reads `SECRET_KEY_BASE` and `DATABASE_URL` from fnox at startup (via init container or startup script)

5. **Bitwarden Access Token Storage (OPEN QUESTION)**
   The Bitwarden machine account access token itself is a secret. It must be on the server for fnox/bws to authenticate. Options:
   - **A. Manual one-time setup**: Engineer SSHs to server, creates `/root/.bws/config` or env var. Ansible playbook documents this step.
   - **B. Tiny Ansible Vault file**: One vault-encrypted file `infra/ansible/group_vars/all/bw_token.yml` containing only the machine account access token. Everything else is in Bitwarden.
   - **C. K8s Secret created manually**: Engineer runs `kubectl create secret generic bitwarden-token --from-literal=token=...` after bootstrap. Ansible references it.

   **Recommended**: Option B — one tiny vault file is the least manual intervention and is standard Ansible practice. The vault password itself is in the engineer's personal password manager.

6. **Phoenix Runtime Integration**
   - In `config/runtime.exs`, instead of `System.get_env("SECRET_KEY_BASE")`, call a `FluxVale.Secrets` module that shells out to `fnox get SECRET_KEY_BASE`
   - In dev/test, fallback to `System.get_env()` so developers don't need Bitwarden access to run locally
   - Cache secrets in the application environment after first retrieval to avoid repeated CLI calls

7. **Bitwarden Server Region**
   - Bitwarden account is on the **EU server** (`vault.bitwarden.eu`)
   - The `BWS_SERVER_URL=https://vault.bitwarden.eu` environment variable must be set
   - Added to `/etc/default/bws` on the server and exported in Ansible tasks

8. **Security Boundaries**
   - The Bitwarden machine account access token has read-only access to the `FluxVale Platform` project
   - No direct customer access to fnox or Bitwarden
   - fnox/bws CLI runs only during bootstrap and Phoenix startup, not per-request

## References

- Parent epic: None (standalone task, but related to fluxvale-m71 Server Provisioning)
- Related tasks: fluxvale-m71.12 (cert-manager), fluxvale-m71.14 (CloudNativePG), fluxvale-m71-jfr (Grafana Alloy)
- Architecture doc: `docs/infra/architecture.md`
- Phoenix runtime config: `apps/platform/config/runtime.exs`
- fnox repo: https://github.com/jdx/fnox
- fnox docs: https://fnox.jdx.dev/
- Bitwarden Secrets Manager: https://bitwarden.com/products/secrets-manager/
- Bitwarden SM CLI (`bws`): https://github.com/bitwarden/sdk-sm

## Validation

- [x] `fnox.toml` is committed to the repo with Bitwarden SM references (no plaintext secrets)
- [x] Ansible `fnox` role installs fnox CLI and Bitwarden SM CLI (`bws`) on the server
- [x] Ansible creates `cloudflare-api-token` K8s Secret from Bitwarden via fnox
- [x] Phoenix can load `SECRET_KEY_BASE` from fnox/Bitwarden in production
- [ ] cert-manager ClusterIssuer references the Cloudflare token Secret (pending m71.12)
- [x] Dev/test environments work without Bitwarden (fallback to env vars)
- [x] `mix test` passes (no regressions)
- [x] Ansible bootstrap is idempotent (re-running doesn't duplicate secrets)
- [x] Documentation updated: `docs/infra/architecture.md`, `docs/infra/rotate-bitwarden-token.md`

## Completion

- **Status:** Closed
- **Claimed at:** 2026-05-20
- **Closed at:** 2026-05-20
- **Merged via:** PR #68
- **Outcome:** Integrated fnox with Bitwarden Secrets Manager for platform secrets. Ansible installs fnox/bws, creates K8s Secrets, and Phoenix loads runtime secrets via `FluxVale.Secrets` with full test coverage.
