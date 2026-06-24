## Goal

Deploy a test pod via the platform API through the full create → deploy → running flow, and verify it is reachable via `https://<slug>.staging.fluxvale.app` with valid TLS.

## Context

This is child 3 (closeout) of the "Enable platform K8s deployment pipeline" epic (fluxvale-j24). It validates that all three blockers are resolved and that the create pod rework (q6q) works end-to-end.

This task completes the acceptance criteria for q6q (manual E2E validation) and builds confidence for i2q.3 (production subdomain E2E validation).

**⚠️ Live server execution required** — this task deploys to the staging cluster on the Nuremberg server. Must ask for explicit permission before deploying.

## Decisions

- **Test app:** Use the existing catalog AppVersion (kavita v0.9.0.2) since it's the only one seeded.
- **Authentication:** Staging uses full OIDC via Authentik. Options: (a) manual browser login to get a session cookie, (b) use the API directly with a pre-authenticated session.
- **Verification method:** `curl -v https://<slug>.staging.fluxvale.app` from the server itself (SSH).
- **Rollback:** Destroy the test pod after verification.

## Scope

**In scope:**
- Authenticate to staging API
- Create a pod via `POST /api/json/pods` with the new flow (app_version_id + region: "eu")
- Deploy via `PATCH /api/json/pods/:id/deploy`
- Poll until status == "running"
- Verify subdomain reachability + TLS
- Destroy test pod

**Out of scope:**
- Production E2E (i2q.3)
- Custom domains (i2q.4-i2q.6)

## References

- Parent epic: fluxvale-j24
- Depends on: fluxvale-j24.1 (RBAC + cert), fluxvale-j24.2 (K8s client + domain)
- Validates: q6q acceptance criteria
- Precedes: i2q.3 (production E2E)
- Pod API: POST /api/json/pods, PATCH /api/json/pods/:id/deploy
- Staging URL: https://staging.fluxvale.com

## Validation

- [ ] Pod created with app_version_id + region (no manual image/port/cluster_id)
- [ ] Image and port derived server-side from AppVersion
- [ ] Cluster resolved from region "eu"
- [ ] Pod reaches status "running" after deploy
- [ ] `kubectl get pods -n app-<id>` shows Running
- [ ] `curl -v https://<slug>.staging.fluxvale.app` returns HTTP 200
- [ ] TLS certificate is valid wildcard for *.staging.fluxvale.app
- [ ] Test pod destroyed after verification

## Completion

- **Status:** Planning
- **Claimed at:** —
