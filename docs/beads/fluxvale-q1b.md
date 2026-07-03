# fluxvale-q1b — First-run credential bootstrapping (RepoCloud-style)

**Type:** epic · **Priority:** P1 (launch, v1 scope) · **Status:** OPEN
**Depends on:** `fluxvale-1pc` (configurable env vars via schema)

## Goal
When a user spins up a fresh app instance, the platform either auto-generates strong initial admin credentials OR lets the user supply a username/password at create time — then surfaces the generated creds once after deploy. Mimics the RepoCloud deploy UX.

## Why it's viable (researched)
The backbone already exists: the `configurable_env_vars` schema on `AppVersion` (`seeds/catalog_data.ex:39`) supports `secret: true`, `default`, `required`, `type`, and the deployer injects those values into the pod's `app-env` Secret (`derive_from_app_version.ex`, `validate_env_vars_against_schema.ex`). A credential is just a secret env var whose value comes from a generator instead of user input.

## What exists vs. what's needed
| Need | Status |
|------|--------|
| Mark an env var as a credential | ✅ `secret: true` exists |
| User supplies username/password at create time | 🟡 credential input UI (builds on `fluxvale-1pc.3`) |
| Auto-generate a strong password when not user-supplied | ❌ `auto_generate` schema flag + generator |
| Surface generated creds once after deploy | ❌ storage + one-time reveal UI |
| Pair username + password as one logical credential | ❌ small schema concept |

## The catch: app support varies
Only works for apps that **read admin creds from env vars on first boot**. Each catalog entry must declare its initial-cred env var(s); only qualifying apps get the feature.
- **SilverBullet — ideal first candidate.** Entire auth is one env var: `SB_USER=user:pass`.
- **Kavita / PocketID — first-run setup wizards.** Not cleanly env-driven; need investigation or excluded from v1.

## What it requires (to decompose when prioritized)
1. Extend `configurable_env_vars` schema: `auto_generate` (+ options) and a username+password credential-group concept.
2. Credential generator service (strong random password).
3. Deployer: source generated values into the `app-env` Secret.
4. Storage/reveal: persist generated creds (encrypted on Pod, or K8s Secret readback) + one-time reveal.
5. Frontend: credential fields in `CreatePodForm` (masked input + "auto-generate" toggle) + post-deploy reveal.

## Decisions (to make when prioritized)
- Launch vs post-launch? **Decision: include at launch as P1 (v1 scope).** v1 = single auto-generated secret env var + one-time reveal, showcased on SilverBullet's `SB_USER`. **DEFER to post-launch:** username+password pairing, multi-credential groups, wizard-app investigation (Kavita/PocketID). Critical-path risk: depends on `fluxvale-1pc.3` (schema env form, still Planning).
- One-time reveal vs re-displayable.
- Where to store generated creds.

## References
- Depends on `fluxvale-1pc`; reference: https://repocloud.io/
- SilverBullet auth: https://silverbullet.md/Authentication (`SB_USER=user:password`)
- Seed schema: `apps/platform/lib/flux_vale/seeds/catalog_data.ex`; deployer: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod/{derive_from_app_version,validate_env_vars_against_schema}.ex`
