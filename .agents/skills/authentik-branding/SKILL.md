---
name: authentik-branding
description: Guides theming/branding the FluxVale Authentik instance (id.fluxvale.com) — logo, title, background, and accent-color CSS — via Terraform. Covers the tofu credentials workflow, the authentik_brand resource, and the non-obvious PatternFly CSS-variable theming technique.
when_to_use: Activate when the user wants to change Authentik's look (logo, title, favicon, flow background, button/link/accent colors), add a brand, or debug why Authentik branding/CSS isn't applying.
---

# Authentik Branding & Theming

This skill guides changes to the appearance of the FluxVale Authentik instance at `https://id.fluxvale.com`. Branding is managed as code in `infra/opentofu/authentik/` and applied to the **live** server with `tofu`.

## When to Use

Activate whenever:

- The user wants to change the Authentik logo, title, favicon, or flow background.
- The user wants to recolor the Authentik flow UI accent (buttons, links, inputs).
- The user says "brand Authentik", "theme the login page", or "match Authentik to FluxVale".
- Authentik branding/CSS was applied but isn't visible (debugging).

## Prerequisites

- Tools via `mise install`: `tofu`, `fnox`, `bws` (Bitwarden Secrets Manager CLI).
- `BWS_ACCESS_TOKEN` in your environment (from Ansible Vault / Bitwarden).
- The live-server rule: `tofu plan` is read-only (no permission needed); **`tofu apply` against `id.fluxvale.com` requires explicit user permission** — load and follow the `live-server-testing` skill before applying.

## The setup (read this first)

- **Server:** live Authentik at `https://id.fluxvale.com`. TF config: `infra/opentofu/authentik/`. State: S3 backend in R2 (`fluxvale-infrastructure` bucket). The `.terraform.lock.hcl` is gitignored — the provider version resolves from the constraint in `versions.tf`.
- **⚠️ Provider pin must match the server.** The provider is pinned `~> 2026.x` to match the deployed Authentik (e.g. `2026.5.x`). A skew (older provider vs newer server) breaks `tofu plan` — e.g. the `2025.2` provider couldn't read `2026.5` email stages (`token_expiry` schema changed). If `tofu plan` fails with an HTTP unmarshal error, bump the provider to match the server's version before anything else.
- **Brand:** `authentik_brand.fluxvale` is scoped to `domain = "id.fluxvale.com"` (more-specific than the `authentik-default` fallback, so it takes precedence). Editing it rebrands every flow page on that host.

## Running tofu (credentials workflow)

The sensitive vars (`authentik_token`, Postmark keys) and the R2 backend creds come from Bitwarden via `fnox` (config lives in `infra/secrets/fnox.toml`, under the **`infrastructure`** profile). `fnox` must be run from `infra/secrets/` (it does not discover the config from the repo root).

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
tofu init -input=false          # first time, or after a provider bump
tofu validate && tofu fmt -check
tofu plan -input=false          # read-only — no permission needed
tofu apply -auto-approve -input=false   # ⚠️ LIVE — requires explicit permission
```

`tofu validate` / `tofu fmt -check` run without creds/backend and are what the `Infra CI` job enforces on PRs. After any apply, re-run `tofu plan` and confirm **"No changes"** (zero drift) before finishing.

## What the brand resource can set

`authentik_brand` exposes: `domain`, `branding_title`, `branding_logo`, `branding_favicon`, `branding_default_flow_background`, `branding_custom_css`, `attributes`, and flow routing (`flow_authentication`, `flow_invalidation`, …). Logos/backgrounds are **public URLs** — host the asset on `www.fluxvale.com` (put it in `apps/web/public/`, merge, wait for the web deploy, confirm `HTTP 200`) **before** the `tofu apply` that references it.

| Goal                         | Field                                                                 | Notes                                                                                   |
| ---------------------------- | --------------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| Title (tab/header)           | `branding_title`                                                      |                                                                                         |
| Logo + favicon               | `branding_logo` / `branding_favicon`                                  | URL of the mark                                                                         |
| Flow background              | `branding_default_flow_background` + each `authentik_flow.background` | Flows have their own explicit `background` that overrides the brand default — set both. |
| Accent color (buttons/links) | `branding_custom_css`                                                 | See the deep-dive below.                                                                |

## Accent-color theming (the hard part)

Authentik's flow UI is built on **PatternFly 4** + Lit web components. Two non-obvious rules make this tricky:

1. **Use CSS variables, not selectors.** The flow UI lives in Lit **shadow DOM**. CSS custom properties inherit through the shadow boundary; class/element selectors (`.pf-c-button`, `a`) **cannot** reach inside it. The docs explicitly recommend variables.
2. **`html:root`, not `:root`.** Authentik's flow CSS (`/static/dist/styles/flow-<version>.css`) defines the PF palette at `:root` with the default blue. A `:root { … }` override **ties on specificity and loses on source order → nothing changes.** Use the higher-specificity **`html:root`** selector so your override wins.
3. **Links are a separate palette.** `--pf-global--link--Color` is a hardcoded blue, not `var(--primary)`. Override the **full** primary palette **and** the link palette.
4. **`chomp()` the heredoc.** Authentik stores `branding_custom_css` with **no trailing newline**; an HCL heredoc adds one → a perpetual plan diff. Wrap with `chomp(<<-EOT … EOT)`.

The working FluxVale amber accent (brand-600 primary, brand-700 hover, brand-500 light; `oklch`):

```hcl
branding_custom_css = chomp(<<-EOT
  html:root {
    --pf-global--primary-color--100: oklch(60% 0.17 50);
    --pf-global--primary-color--200: oklch(52% 0.15 48);
    --pf-global--primary-color--300: oklch(60% 0.17 50);
    --pf-global--primary-color--light-100: oklch(72% 0.17 55);
    --pf-global--primary-color--dark-100: oklch(60% 0.17 50);
    --pf-global--active-color--100: oklch(60% 0.17 50);
    --pf-global--active-color--300: oklch(52% 0.15 48);
    --pf-global--active-color--400: oklch(52% 0.15 48);
    --pf-global--link--Color: oklch(60% 0.17 50);
    --pf-global--link--Color--hover: oklch(52% 0.15 48);
    --pf-global--link--Color--light: oklch(72% 0.17 55);
    --pf-global--link--Color--light--hover: oklch(60% 0.17 50);
    --pf-global--link--Color--dark: oklch(60% 0.17 50);
    --pf-global--link--Color--dark--hover: oklch(52% 0.15 48);
    --pf-global--link--Color--visited: oklch(52% 0.15 48);
  }
  html:root[data-theme="dark"] {
    --pf-global--primary-color--100: oklch(72% 0.17 55);
    --pf-global--primary-color--300: oklch(72% 0.17 55);
    --pf-global--primary-color--light-100: oklch(78% 0.15 58);
    --pf-global--primary-color--dark-100: oklch(72% 0.17 55);
    --pf-global--link--Color: oklch(72% 0.17 55);
    --pf-global--link--Color--hover: oklch(78% 0.15 58);
    --pf-global--link--Color--light: oklch(78% 0.15 58);
    --pf-global--link--Color--dark: oklch(72% 0.17 55);
  }
EOT
)
```

### Discovering tokens (when something won't recolor)

There's no comprehensive docs of Authentik's CSS variables. Fetch the live flow CSS and grep:

```bash
curl -sS "https://id.fluxvale.com/if/flow/fluxvale-production-authentication/" \
  | grep -oE 'href="[^"]*\.css"'     # find the stylesheet URL, e.g. flow-2026.5.2.css
curl -sS "https://id.fluxvale.com/static/dist/styles/flow-2026.5.2.css" -o /tmp/flow.css
grep -oE -- "--pf-global--[a-z-]*:[^;}]*" /tmp/flow.css | sort -u   # list tokens + values
grep -oE -- "primary-color--[0-9a-z-]*" /tmp/flow.css | sort | uniq -c   # which are actually used
```

Then override the relevant token at `html:root` (higher specificity). Confirm it's actually injected after apply:

```bash
curl -sS "https://id.fluxvale.com/if/flow/fluxvale-production-authentication/" \
  | grep -oE -- "html:root[^{]*\{[^}]*--pf-global--primary-color--100: oklch\(60% 0.17 50\)"
```

### "My CSS applied but nothing changed"

1. **Hard-refresh / incognito** — Authentik + CDNs cache the flow page aggressively.
2. **Wrong specificity** — did you use `:root` instead of `html:root`? (see rule 2)
3. **Wrong token** — is the element using a PF variable, `--ak-*`, or a hardcoded value? Grep the flow CSS.
4. **`branding_custom_css` silently unsupported on an old provider** — confirm the provider pin matches the server (see the provider-skew warning). The field was rejected on the `2025.2` provider.

## Validation (after every apply)

- `tofu plan` → **"No changes"** (zero drift).
- API check: `GET /api/v3/core/brands/` → the `id.fluxvale.com` brand shows your values.
- For CSS/background: fetch a flow page and confirm the rule/URL is present in the HTML (see the grep above).
- **Visual check is mandatory for CSS** — have a human hard-refresh a flow page and confirm buttons/links render correctly. CSS variable theming can't be verified from the server side alone.
- Health/OIDC: `https://id.fluxvale.com/-/health/live/` → 200; `…/application/o/fluxvale-production/.well-known/openid-configuration` → 200 (branding changes are cosmetic, but confirm nothing else drifted).

## References

- FluxVale brand tokens: `apps/web/src/index.css` (brand-500/600/700 are `oklch(72% / 60% / 52%)`).
- Authentik custom CSS docs: https://docs.goauthentik.io/brands/custom-css/
- Authentik brand TF resource: https://github.com/goauthentik/terraform-provider-authentik/blob/main/docs/resources/brand.md
- Live apply workflow: the `live-server-testing` skill (permission gate).
- Delivered via: `fluxvale-0vj.10` (title/logo/favicon), `fluxvale-537` (background), `fluxvale-4wi` (accent); provider bump `fluxvale-2wf`.
