# fluxvale-bbt — Staging wildcard cert uses LE staging issuer (untrusted in browsers)

**Priority:** P1 · **Type:** bug · **Ships with:** `fluxvale-kyd` (same PR)

## Goal

Switch the `*.staging.fluxvale.app` wildcard Certificate from the
`letsencrypt-staging` ClusterIssuer (untrusted in browsers) to
`letsencrypt-production`, so customer pods deployed to staging are reachable
from a browser without a TLS warning. The `.app` TLD is HSTS-preloaded, so
Chromium refuses the connection with no override option — the current state
blocks all browser access to staging customer pods.

## Context

Surfaced during the `fluxvale-ozu.6` staging E2E (2026-07-22). After deploying
a Kavita pod and verifying the `pending → deploying → starting → running`
lifecycle worked end-to-end at the API/K8s layer (server-side `curl` returned
HTTP 200), the engineer's browser still refused the connection with a
"website sent back unusual and incorrect credentials" + HSTS error.

Inspection via SSH+kubectl confirmed the cert being served has issuer
`(STAGING) Dastardly Durum YR1` (Let's Encrypt staging CA), not a trusted
public CA. Source-of-truth is `infra/kubernetes/cert-manager/certificate-staging.yaml:19`
where `issuerRef.name: letsencrypt-staging`. Both ClusterIssuers exist on the
cluster (`letsencrypt-production` with `server: acme-v02.api.letsencrypt.org`,
`letsencrypt-staging` with `server: acme-staging-v02.api.letsencrypt.org`),
so the production issuer is available — this is purely a config mistake.

## Decisions

- **One-line source fix only in this PR.** Change
  `infra/kubernetes/cert-manager/certificate-staging.yaml:19` from
  `letsencrypt-staging` to `letsencrypt-production`. No other change.
- **Post-merge live-apply session (separate, gated by `live-server-testing`).**
  Flux's `image-automation` / `kustomization` controllers don't watch
  `infra/kubernetes/cert-manager/**` (it's not wired into Flux's
  `GitRepository` source — the staging overlay only references
  `../base/apps`, `namespace.yaml`, `ingressroute.yaml`, `certificate.yaml`).
  The fix needs a manual `kubectl apply` against staging to land. That's a
  live-server operation requiring explicit permission.
- **Cert re-issue behavior:** changing the `issuerRef` is a Certificate spec
  change — cert-manager detects it and issues a new cert via the new issuer,
  replacing the existing Secret. No manual deletion needed. Allow ~1-2 min
  for the Order + Challenge (Cloudflare DNS-01) to complete.
- **Why not just `letsencrypt-staging` for safety?** The pattern of using LE
  staging during initial setup to avoid burning rate limits made sense when
  the wildcard was first issued (`fluxvale-i2q.1`, 2026-05-20). But staging
  is now stable and the staging CA is fundamentally unusable for browsers.
  Production LE is fine — the rate limit for a single cert is generous.
- **⚠️ Live server execution required for the live-apply step.** The PR
  itself ships source-only (no live execution); the post-merge apply
  requires explicit engineer permission per AGENTS.md Live Server Execution
  Rule.

## Scope Boundaries

**In scope:** 1-line YAML change to flip `issuerRef.name`.
**Out of scope:** changing the production wildcard (`*.fluxvale.app`) issuer;
introducing monitoring/alerting for cert validity; adding the cert-manager
Certificate to Flux's source tree (separate concern — the staging overlay
already references `certificate.yaml` locally, but `cert-manager/` itself
isn't Flux-managed).

## References

- Surfaced in: `fluxvale-ozu.6` closeout E2E (2026-07-22)
- Source file: `infra/kubernetes/cert-manager/certificate-staging.yaml:19`
- Staging overlay cert reference: `infra/flux/staging/certificate.yaml`
- Companion fix: `fluxvale-kyd` (web APP_DOMAIN)
- cert-manager docs on issuerRef changes: cert-manager re-issues on spec change

## Validation

**PR-side (offline, runs in CI):**
- `yamllint` on changed YAML.
- Manual `kubectl kustomize infra/flux/staging/` to confirm the overlay still
  builds (the `cert-manager/` directory is not part of the kustomize chain,
  but verify the change doesn't break anything that is).

**Live-apply (post-merge, gated on permission):**
- `kubectl apply -f infra/kubernetes/cert-manager/certificate-staging.yaml`
  against staging.
- Wait ~1-2 min; verify via
  `kubectl -n platform get certificate wildcard-staging-fluxvale-app`
  shows `READY: True` and the new CertificateRequest's issuer is production.
- `echo | openssl s_client -connect long-morning-0747.staging.fluxvale.app:443 -servername long-morning-0747.staging.fluxvale.app | openssl x509 -noout -issuer`
  returns a trusted LE issuer (`R3` / `R10` / `R11` etc., NOT
  `(STAGING) Dastardly Durum YR1`).
- Browser load of `https://long-morning-0747.staging.fluxvale.app/` succeeds
  with no TLS/HSTS error (also requires `fluxvale-kyd` to land for the UI
  link to point at the right domain).

## Completion

- **Status:** Closed
- **Claimed at:** 2026-07-22
- **Merged via:** PR #316 — https://github.com/fluxvale/fluxvale/pull/316
- **Outcome:** Source fix shipped (1-line `issuerRef` swap in `certificate-staging.yaml`). Live-apply (post-merge, gated) re-issues the cert via `letsencrypt-production`. Unblocks browser access to staging customer pods (combined with `kyd`).
