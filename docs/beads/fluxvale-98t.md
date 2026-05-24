# beads Task: 98t — Evaluate and implement feature flag system for trunk-based development

## Goal
Design and implement a feature flag system that enables true trunk-based development, where staging and production both deploy from `main` and features are controlled by flags rather than separate releases.

## Context
We currently use independent app versioning (`platform-v*`, `web-v*`) with manual GitHub Releases. This creates friction and makes "latest release" ambiguous. We want to move to trunk-based deployment where `main` is continuously deployed to both environments, with feature flags controlling rollout.

## Decisions

### Option A: Self-hosted FlagSmith (User's preference)
- **Pros:** Mature open-source platform, official Elixir + React SDKs, Docker/K8s ready, supports percentage rollouts, A/B testing, user targeting
- **Cons:** Additional infrastructure burden (FlagSmith API + UI + PostgreSQL + Redis), another service to monitor/backup/upgrade, complexity for solo dev pre-launch
- **Effort:** High — requires K8s manifests, ingress, TLS, DB setup, local dev integration

### Option B: Lightweight in-house flags (Recommended)
- **Approach:** `features` table in existing PostgreSQL + Phoenix API + React context
- **Pros:** Zero new infrastructure, native Elixir/PostgreSQL integration, trivial local dev, instant rollback via config PR
- **Cons:** No advanced targeting (percentage rollouts, user segments), will need migration to FlagSmith later if those features become critical
- **Effort:** Low — can be built in a single PR

### Recommendation: Start with Option B, plan migration to Option A

For a solo developer pre-launch, the in-house system gives 90% of the value with 10% of the complexity. Feature flags don't need to be a platform decision today — they just need to exist so you can ship safely.

**Migration path:** When you need percentage rollouts or user targeting (post-launch), migrate to FlagSmith. The migration is mechanical: replace `Features.enabled?(:feature)` calls with FlagSmith SDK calls.

## Proposed Lightweight Architecture

### 1. Database Schema
```sql
CREATE TABLE features (
  name VARCHAR(255) PRIMARY KEY,
  enabled BOOLEAN NOT NULL DEFAULT false,
  description TEXT,
  inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_features_enabled ON features(enabled);
```

### 2. Phoenix API
- `GET /api/features` — returns `{features: [{name: "new_dashboard", enabled: true}]}`
- Flag state loaded once at app startup, refreshed on demand
- Admin-only endpoint to toggle flags (or direct DB access initially)

### 3. React Integration
- Feature flags fetched at app boot via `/api/features`
- React context `FeatureFlagsProvider` makes flags available throughout the app
- Helper hook `useFeatureFlag("new_dashboard")` returns boolean
- Flag OFF → UI doesn't render the new component

### 4. Per-Environment Configuration
- Staging: All new features default to `enabled: true`
- Production: All new features default to `enabled: false`
- Seed data per environment sets initial state

### 5. Deployment Pipeline
- `main` push → build SHA-tagged images → deploy to staging
- Same SHA-tagged images promoted to production via FluxCD
- No version bumps, no GitHub Releases
- CHANGELOGs stay as `[Unreleased]` only

## Validation

- [ ] Feature flag table exists in PostgreSQL
- [ ] `/api/features` endpoint returns active flags
- [ ] React app reads flags at boot and conditionally renders UI
- [ ] Flag toggle changes reflect immediately (or on next deploy)
- [ ] Staging and production can have different flag states
- [ ] CI passes with new feature flag system

## Open Questions

1. Should flags be environment-scoped in the DB (one row per env) or should we use K8s ConfigMap per environment?
2. Do we need flag state to update without redeploying? (Requires polling or WebSocket)
3. Should we support per-user flags now, or defer that to FlagSmith migration?

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** PR #
- **Outcome:** 
