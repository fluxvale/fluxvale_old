---
name: tofu-workflow
description: How to run OpenTofu (plan/validate/fmt/apply) in the FluxVale repo — the opentofu directories, the fnox/Bitwarden credentials workflow for remote backends, the R2 state backend, and the live-apply permission gate.
when_to_use: Activate when the user wants to run tofu (plan/apply/init/validate) against any infra/opentofu directory, work with the Terraform state, or debug tofu credential/backend errors.
---

# OpenTofu (tofu) workflow

How to run `tofu` against the FluxVale infra. There are two kinds of OpenTofu roots in this repo, with very different credential/permission profiles.

## When to Use

Activate whenever:

- The user wants `tofu plan`, `tofu apply`, `tofu init`, or `tofu validate` in `infra/opentofu/`.
- Working with Terraform state, the R2 backend, or fnox/Bitwarden secrets.
- Debugging "Missing region value", "failed to refresh cached credentials", or "no configuration file found" from fnox.

## The opentofu directories

| Dir                        | Backend                             | Credentials         | Permission to apply                                                             |
| -------------------------- | ----------------------------------- | ------------------- | ------------------------------------------------------------------------------- |
| `infra/opentofu/local`     | **local** (kind dev cluster)        | none                | none — local kind cluster; use the Makefile targets                             |
| `infra/opentofu/authentik` | **R2 (S3-compatible)** remote state | fnox (Bitwarden SM) | **required** — live `id.fluxvale.com`; load `live-server-testing` and ask first |
| `infra/opentofu/modules`   | n/a — shared modules (not a root)   | —                   | —                                                                               |

`.terraform.lock.hcl` is **gitignored** everywhere — the provider version resolves from the constraint in each dir's `versions.tf` at `tofu init` time.

## Local dev cluster (`infra/opentofu/local`)

No credentials, no permission gate — it's a local kind cluster.

```bash
make dev-cluster       # tofu init + apply (creates the kind cluster)
make destroy-cluster   # tofu destroy -auto-approve
```

`make dev-cluster` also writes the kubeconfig via `tofu ... output -raw kubeconfig`.

## Remote state (the `authentik` dir, and any future remote root)

State lives in **Cloudflare R2** (S3-compatible), bucket `fluxvale-infrastructure`, key e.g. `authentik/terraform.tfstate`. The backend config (bucket + endpoint) is stored locally in `.terraform/terraform.tfstate` after the first `init`; only the **access keys + region** are needed at runtime (via env).

### Credentials via fnox (Bitwarden Secrets Manager)

Secrets are referenced in `infra/secrets/fnox.toml` and fetched with the `fnox` CLI (which wraps `bws`). Two gotchas that cost real time once:

1. **`fnox` must be run from `infra/secrets/`** — it does not discover `fnox.toml` from the repo root or parents.
2. **Use the right profile.** Most app/platform secrets are under the default profile; **infrastructure** secrets (Authentik token, R2 state creds, Ansible vault password) are under the **`infrastructure`** profile: `fnox -P infrastructure get <NAME>`.

### The credential block

**Shortcut:** `source infra/secrets/load-tf-env-authentik.sh` loads all env vars for the authentik dir in one command. For other dirs (or manual control), set these before every `tofu` command (R2 backend + the module's sensitive vars):

```bash
cd infra/secrets
export AWS_ACCESS_KEY_ID="$(fnox -P infrastructure get TF_STATE_R2_ACCESS_KEY_ID)"
export AWS_SECRET_ACCESS_KEY="$(fnox -P infrastructure get TF_STATE_R2_SECRET_ACCESS_KEY)"
export AWS_REGION=auto
export TF_VAR_authentik_token="$(fnox -P infrastructure get AUTHENTIK_TOKEN)"
export TF_VAR_postmark_api_key_staging="$(fnox get POSTMARK_API_KEY)"
export TF_VAR_postmark_sender_email_staging="$(fnox get POSTMARK_SENDER_EMAIL)"
export TF_VAR_postmark_api_key_production="$(fnox -P production get POSTMARK_API_KEY)"
export TF_VAR_postmark_sender_email_production="$(fnox -P production get POSTMARK_SENDER_EMAIL)"
cd ../opentofu/authentik
```

(Each remote root will have its own `TF_VAR_*` set — read the dir's `variables.tf` for the list.)

### The run

```bash
tofu init -input=false                       # first time, or after a provider bump (-upgrade to re-resolve)
AWS_REGION=auto tofu validate                # no creds needed; what Infra CI enforces
tofu fmt -check                              # also enforced by Infra CI
tofu plan -input=false                       # read-only — NO permission needed
tofu apply -auto-approve -input=false        # ⚠️ LIVE — requires explicit permission (see below)
```

`AWS_REGION=auto` (or any value) is needed even for `validate`/`providers schema` because the `s3` backend block is evaluated — without it you get `Missing region value`. (`validate` itself doesn't contact the backend.)

## ⚠️ Live-apply permission gate

`tofu apply` on a **remote** root (authentik today) changes the live server. Per the repo's Live Server Execution Rule and the `live-server-testing` skill:

1. **Load `live-server-testing`.**
2. Run `tofu plan` first (read-only) and review it — look for resources being **destroyed** or **recreated**, and for drift that would change unrelated attributes (e.g. redirect URIs, flow UUIDs).
3. Present a clear summary (what changes, expected outcome, rollback) and **ask explicitly** for permission.
4. After apply: re-run `tofu plan` and confirm **"No changes"** (zero drift) before finishing.

`tofu plan` and `tofu validate`/`tofu fmt` do **not** need permission.

## Pitfall: provider/server version skew

The provider pin in each dir's `versions.tf` **must match the deployed server version**. A skew silently breaks `tofu plan` with an HTTP unmarshal error long before any apply. Concrete case: the authentik provider was pinned `~> 2025.2.0` while the server ran `2026.5.2`; the 2025.2 provider couldn't read the server's email stages (`token_expiry` changed from `int32` to a duration string), blocking all plan/apply until the pin was bumped to `~> 2026.5`.

**Rule:** when upgrading a service's Helm chart, bump its TF provider pin in the same change. If `tofu plan` fails with a JSON unmarshal error on a `GET /api/v3/...`, suspect this first.

## References

- `live-server-testing` skill — the permission protocol + dry-run/validation discipline.
- `authentik-branding` skill — Authentik-specific theming on top of this workflow.
- `infra/secrets/fnox.toml` — the secret→Bitwarden mappings (profiles: default/staging, `production`, `infrastructure`).
- `.coverage-baseline.json` is unrelated (that's the quality-gate skill).
