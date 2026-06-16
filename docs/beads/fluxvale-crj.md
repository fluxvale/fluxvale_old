# beads Task: fluxvale-crj — Upgrade Authentik from 2025.2.4 to 2026.5.2

## Goal

Sequentially upgrade Authentik from 2025.2.4 to the latest 2026.5.2 to get the `SessionEndStage` auto-redirect for `post_logout_redirect_uri` (added in 2026.5, PR #20011) and fix multiple CVEs.

## Context

The RP-initiated logout flow works correctly (ID token captured, end-session URL with `id_token_hint`, `post_logout_redirect_uri` validated), but Authentik 2025.2.4 shows a "you've logged out" page instead of auto-redirecting. The `SessionEndStage` auto-redirect code exists in newer versions but not in 2025.2.4.

Additional motivation:
- **CVE-2026-25227** affects versions before 2025.8.6 — our 2025.2.4 is vulnerable
- Multiple other CVEs fixed in 2026.5.3
- 2026.5 introduces a Rust worker entrypoint (~200MB memory savings per worker)
- We're over a year behind on releases

Authentik docs mandate sequential upgrades — **do not skip** major.minor versions. Database migrations are tested only against the previous version's schema.

## Decisions

- **Sequential upgrade through all intermediate versions**: 2025.2 → 2025.4 → 2025.6 → 2025.8 → 2025.10 → 2025.12 → 2026.2 → 2026.5. Each step: update Helm values → `helm upgrade` → wait for migrations → verify health.
- **PostgreSQL backup before starting**: Authentik does not support downgrading. Must backup via CloudNativePG `kubectl backup` or `pg_dump` before the first upgrade.
- **Maintenance window required**: Each upgrade step takes ~5-10 min (helm upgrade + migration). Total ~45-80 min for all 8 steps. Users will experience brief Authentik downtime during each step.
- **Helm values changes needed**: Update `global.image.tag` from `2025.2.4` to each target version. Update ConfigMap label `app.kubernetes.io/version`. The 2026.5 release changes default listen address from `0.0.0.0` to `[::]` — verify this doesn't break the Traefik ingress.
- **Expression policy cleanup**: The `fluxvale-logout-redirect-v2` policy created via Django shell (workaround for 2025.2.4) should be removed after upgrading to 2026.5, since the `SessionEndStage` handles the redirect natively.
- **Blueprint `redirect_uri_type: logout`**: Already correct for 2026.5. Keep the updated blueprint entries.
- ⚠️ **Live server execution required** — must ask for permission before each helm upgrade (see AGENTS.md Live Server Execution Rule).

## References

- Upgrade guide: https://docs.goauthentik.io/install-config/upgrade/
- 2026.5 release notes: https://docs.goauthentik.io/releases/2026.5/
- Post-logout redirect support (the feature we need): PR #20011
- RP-initiated logout OIDC certification changes: PR #21815
- CVE-2026-25227: affects versions before 2025.8.6
- Current Helm values: `infra/helm/authentik/values-baremetal.yaml`
- Current blueprint: `infra/authentik/blueprints/fluxvale-logout.yaml`
- Ansible role: `infra/ansible/roles/authentik/tasks/main.yml`
- Related: fluxvale-7kb (RP-initiated logout implementation)

## Upgrade Sequence

For each step:
1. Update `global.image.tag` in `values-baremetal.yaml`
2. Update ConfigMap version label
3. `helm upgrade authentik authentik/authentik -f values-baremetal.yaml --version ^YYYY.M`
4. Wait for pods to be ready (`kubectl rollout status`)
5. Check logs for migration errors
6. Verify login works

| Step | Version | Key changes |
|------|---------|-------------|
| 0 | Backup | `kubectl backup` CloudNativePG cluster |
| 1 | 2025.4.x | — |
| 2 | 2025.6.x | — |
| 3 | 2025.8.x | CVE-2026-25227 fix |
| 4 | 2025.10.x | — |
| 5 | 2025.12.x | — |
| 6 | 2026.2.x | Object lifecycle mgmt, WS-Federation |
| 7 | 2026.5.x | **SessionEndStage auto-redirect** (our fix), Rust worker, IPv6 default |

## Validation

- After each step: verify Authentik admin UI loads, OIDC login works for FluxVale
- After final step (2026.5.3): test full logout flow — sign in → Sign out → should auto-redirect to `https://www.fluxvale.com/` with no intermediate page
- Check for migration errors in worker logs
- Verify blueprint reconciliation (`redirect_uri_type: logout` entries persist)
- Remove the `fluxvale-logout-redirect-v2` expression policy (no longer needed on 2026.5)

## Completion

- **Status:** Closed
- **Merged via:** PR #150
- **Claimed at:** 2026-06-15
- **Completed at:** 2026-06-16

### What was done

1. **PostgreSQL backup**: `pg_dump` via CloudNativePG (1.7MB dump at `/tmp/authentik-backup-pre-upgrade.dump`)
2. **Sequential upgrade** through 7 intermediate versions:
   - 2025.2.4 → 2025.4.1 → 2025.6.4 → 2025.8.4 → 2025.10.3 → 2025.12.4 → 2026.2.3 → 2026.5.2
   - Each step: `helm upgrade` with `-f /tmp/authentik-values.yaml` → wait for migrations → verify health
3. **Key learning**: `--reuse-values` doesn't work across major chart versions (chart structure changed, deployments disappeared). Used `-f /tmp/authentik-values.yaml` instead.
4. **Expression policy workaround** (`fluxvale-logout-redirect-v2`) created via Django shell for 2025.2.4, then deleted after upgrading to 2026.5.2 (crashed with `NameError: name 'flow_plan' is not defined`).
5. **`redirect_uri_type: logout`** applied to both providers (production + staging) via Django shell on live server.
6. **Logout confirmed working end-to-end** — sign in → Sign out → auto-redirect to `https://www.fluxvale.com/` with no intermediate page.

### Codified changes (this PR)

- `infra/ansible/roles/authentik/defaults/main.yml`: chart version `2025.2.4` → `2026.5.2`
- `infra/helm/authentik/values-baremetal.yaml`: image tag `2025.2.4` → `2026.5.2`
- `infra/kubernetes/identity/authentik-blueprint-cm.yaml`: version label updated, `redirect_uri_type: logout` on both providers
- `infra/kubernetes/identity/ingressroute-authentik.yaml`: version label updated
- `infra/authentik/blueprints/fluxvale-logout.yaml`: `redirect_uri_type: logout` on both providers

### Manual steps (already applied to live server)

- `redirect_uri_type: logout` set on both providers via Django shell
- Expression policies `fluxvale-logout-redirect` and `fluxvale-logout-redirect-v2` deleted
- Authentik image upgraded to `2026.5.2` via `helm upgrade` (revision 16)

### Notes

- Blueprint will reconcile on next deploy, making `redirect_uri_type: logout` persistent
- DB backup remains on server at `/tmp/authentik-backup-pre-upgrade.dump`
