# beads Task: dtf — Task i2q.2: Production Subdomain E2E Validation

## Goal

Confirm that pods deployed to the production cluster are reachable via `https://<subdomain>.fluxvale.app` with valid TLS, and fix any routing or cert issues found.

## Context

Production theoretically already works — `ingress_spec/2` uses `fluxvale.app` for `:production` clusters, and the wildcard cert for `*.fluxvale.app` is in place. However, this has **never been end-to-end validated** with a real deployed app. This task closes that gap.

If staging (mda) revealed any issues, apply the same fixes to production. If everything works, this is primarily a verification + documentation task.

## Decisions

- **Verification method**: Deploy a lightweight test app (nginx or whoami) to production, then `curl -v` from an external host
- **Rollback**: The test pod can be destroyed immediately after verification
- **Documentation**: Capture the exact verification commands in the task doc for future engineers

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-mda` (staging subdomain assignment)
- Precedes: `fluxvale-bwr` (custom domain backend)
- Wildcard cert: `docs/beads/fluxvale-m71/fluxvale-m71.13.md`
- Cloudflare DNS: `docs/beads/fluxvale-m71/fluxvale-8bu.md`

## Validation

- [ ] Deploy test pod to production namespace
- [ ] `curl -v https://<subdomain>.fluxvale.app` succeeds with HTTP 200
- [ ] TLS certificate is valid (not self-signed, not expired)
- [ ] Certificate subject includes `*.fluxvale.app`
- [ ] No Traefik 404 or 502 errors
- [ ] Test pod destroyed after verification

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
