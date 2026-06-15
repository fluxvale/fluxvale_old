# beads Task: qhn — Codify Authentik logout flow as blueprint IaC

## Goal

Codify the manual Authentik logout configuration (non-interactive flow + post-logout redirect URIs) as an Authentik Blueprint so it's version-controlled and reproducible.

## Context

After fixing the logout race condition (PR #145), the end-session redirect worked but Authentik showed its "Default Invalidation Flow" confirmation page instead of redirecting immediately to `/`. This was because:
1. The system-wide `default-invalidation-flow` has an interactive `ak-stage-user-logout-form` stage
2. The `post_logout_redirect_uri` wasn't registered in the OIDC providers' redirect URIs

The initial fix was applied manually via the Authentik Django shell. This task codifies it as IaC using Authentik's native Blueprint system.

## Decisions

- **Authentik Blueprint approach** (over Ansible or OpenTofu) — blueprints are Authentik's native declarative IaC. They auto-reconcile, are idempotent, and integrate cleanly with the existing Helm deployment.
- **ConfigMap mounting** — the blueprint YAML is packaged as a K8s ConfigMap and mounted into both server and worker pods at `/blueprints/fluxvale/` via the Helm chart's `blueprints.volumes`/`blueprints.volumeMounts` keys.
- **Ansible role updated** to apply the ConfigMap BEFORE the Helm upgrade, so the volume exists when pods start.
- **Non-interactive flow** (`fluxvale-logout`) with only a `UserLogoutStage` (no confirmation form) — scoped to FluxVale providers only, leaving the system-wide default flow untouched.

## References

- Blueprint YAML: `infra/authentik/blueprints/fluxvale-logout.yaml`
- ConfigMap manifest: `infra/kubernetes/identity/authentik-blueprint-cm.yaml`
- Helm values: `infra/helm/authentik/values-baremetal.yaml` (blueprints section)
- Ansible role: `infra/ansible/roles/authentik/tasks/main.yml`
- Previous fixes: PR #143 (logout to `/`), #144 (end-session URL), #145 (race condition)

## Completion

- **Status:** Closed
- **Closed at:** 2026-06-15
- **Merged via:** PR #146
- **Outcome:** Codified the manual Authentik logout configuration as an Authentik Blueprint mounted via ConfigMap. The blueprint creates a non-interactive `fluxvale-logout` flow and registers post-logout redirect URIs. Verified the Helm chart correctly mounts the ConfigMap into the worker pod.
