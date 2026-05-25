# beads Task: bwr — Task i2q.3: Custom Domain Support (Backend)

## Goal

Create a `Domain` Ash resource and integrate it into the pod deployment flow so users can assign their own domain to a pod, with automatic TLS via cert-manager.

## Context

The `Pod` resource already has `subdomain` (auto-generated). This task adds `custom_domains` support via a separate `Domain` resource. For MVP, limit to **1 custom domain per pod**.

**Prerequisite:** `fluxvale-dtf` (production subdomain E2E) must prove that basic ingress + TLS works end-to-end. Custom domains build on the same pipeline.

## Decisions

- **Separate `Domain` resource** (not JSONB array on `Pod`):
  - `name` — the domain string (e.g., `myapp.example.com`)
  - `status` — enum: `pending` → `verified` → `active` → `error`
  - `certificate_secret_name` — name of the K8s Secret holding the TLS cert
  - `belongs_to :pod`
  - `belongs_to :user` (for authorization, optional if we rely on pod owner)

- **Per-domain Certificate** (not wildcard):
  - For `myapp.example.com`, create a `Certificate` CRD with `letsencrypt-production` ClusterIssuer
  - Use **HTTP-01** challenge (simpler than DNS-01, no DNS provider token needed)
  - HTTP-01 works because Traefik already handles the `/.well-known/acme-challenge/` path

- **CNAME prerequisite**:
  - Before creating the Certificate, validate that the user's domain resolves to our origin IP
  - Query DNS for the domain's A/CNAME record, compare against cluster ingress IP
  - If mismatch, create Domain with status `pending` and return a clear error/message

- **IngressRoute update**:
  - The `Ingress.create` spec needs to support additional `Host()` rules for custom domains
  - Each custom domain gets its own IngressRoute rule pointing to the same service
  - OR: update the existing IngressRoute to add more `Host()` matches

- **Limit**: 1 custom domain per pod for MVP. This keeps the data model and UI simple.

## References

- Parent epic: `fluxvale-i2q`
- Depends on: `fluxvale-dtf` (production E2E validation)
- Precedes: `fluxvale-j61` (domain management API)
- Pod resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/pod.ex`
- Ingress module: `apps/platform/lib/flux_vale/clients/k8s/resources/ingress.ex`
- cert-manager Certificate docs: https://cert-manager.io/docs/usage/certificate/

## Validation

- [ ] `Domain` resource exists with correct attributes and relationships
- [ ] Adding a custom domain to a pod creates a Domain record with status `pending`
- [ ] CNAME validation passes → status becomes `verified` → Certificate CRD created → `active`
- [ ] IngressRoute includes the custom domain Host rule
- [ ] `curl -v https://custom-domain.com` returns the app with valid TLS
- [ ] Domain is deleted when pod is destroyed (cascade)
- [ ] Tests pass with coverage maintained

## Completion

- **Status:** Open
- **Claimed at:**
- **Closed at:**
- **Merged via:**
- **Outcome:**
