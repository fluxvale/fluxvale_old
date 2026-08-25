# 0vj.14: Evaluate and implement Authentik environment isolation

## Goal

Staging and production Authentik environments need separate user stores so the same email/username can exist independently in both environments.

## Context

During the OIDC integration work (PRs #131, #132, #133), we discovered that Authentik's staging and production applications share the same user database. This means:

- A user created during staging signup blocks the same email in production
- No way to have `terence@fluxvale.com` in both staging and production with different passwords/attributes
- Test users in staging pollute the global user directory

## Research Findings

### Authentik "Multi-Tenancy" Reality

Authentik does **NOT** support schema-based multi-tenancy (separate PostgreSQL schemas per tenant). What it offers:

| Feature | What it actually does |
|---------|----------------------|
| **Brands** (formerly Tenants) | Domain-based routing to different flows/UI. **All brands share the same user DB.** No data isolation. |
| `AUTHENTIK_POSTGRESQL__DEFAULT_SCHEMA` | Controls which single PostgreSQL schema to use. Not a multi-tenancy setting. |

### Options

#### Option A: Separate Authentik Instances (Recommended for true isolation)

- Deploy a second Authentik release in `identity-staging` namespace
- Each instance has its own PostgreSQL, Redis, and worker
- Complete data isolation: separate users, groups, applications, flows
- Same email/username can exist in both instances independently
- **Pros**: True isolation, clean separation, no cross-environment contamination
- **Cons**: Double the resources (~512Mi RAM per instance + DB), separate Terraform states, separate upgrade cycles
- **Infra changes**: New namespace, new CloudNativePG cluster, new Helm release, new Traefik IngressRoute (e.g., `staging-id.fluxvale.com`)

#### Option B: Single Instance + Group Policies (Lighter weight)

- Keep one Authentik instance with Brands for domain routing
- Use Authentik policies to restrict application access by group membership
- Users are global — same email can only exist once
- Staging users get "Staging Access" group, production users get "Production Access" group
- **Pros**: Minimal infra change, single deployment to manage
- **Cons**: No true user isolation, same email restriction remains, staging test users visible in production

### Terraform Provider Support

The `goauthentik/authentik` provider (version `~> 2025.2.0`, currently in use) supports:

- `authentik_brand` resource — for domain-based routing (Brands)
- All existing resources work per-instance

If we go with Option A (separate instances), each instance needs its own Terraform state and provider config pointing to its own URL.

## Decisions

- [ ] Choose Option A (separate instances) or Option B (policies)
- [ ] If Option A: DNS strategy (subdomain per environment vs path-based)
- [ ] If Option A: Resource allocation (can the Netcup RS 2000 handle two Authentik instances?)

## Reference

- Authentik Brands docs: https://goauthentik.io/docs/sys-mgmt/brands
- Current Authentik TF: `infra/opentofu/authentik/main.tf`
- Current Helm values: `infra/helm/authentik/values-baremetal.yaml`
- Beads epic: `fluxvale-0vj`
