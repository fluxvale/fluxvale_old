# beads Task: dyu — Implement FlagSmith and transition to trunk-based development

## Goal
Deploy FlagSmith on the FluxVale cluster as a dogfooded app, integrate it with Phoenix and React, and transition the deployment pipeline from release-based to trunk-based.

## Context
We currently use independent app versioning (`platform-v*`, `web-v*`) with GitHub Releases and manual tag-based production deploys. We want to move to true trunk-based development where both staging and production deploy from `main`, with feature flags controlling rollout.

## Decisions

### 1. FlagSmith Deployment
- **Method:** Self-hosted via Kubernetes manifests (not Helm) — dogfoods our app deployment pipeline
- **Database:** Separate PostgreSQL instance (FlagSmith manages its own schema; co-locating with FluxVale DB is risky)
- **Ingress:** `flags.fluxvale.io` via existing Traefik + cert-manager
- **Storage:** FlagSmith uses file storage for exports; we'll use a PersistentVolumeClaim
- **Redis:** Required for caching; deploy as a simple StatefulSet

### 2. Trunk-Based Transition — What to Undo

| Current | New |
|---------|-----|
| Version bump PRs (`mix.exs`, `package.json`) | Remove — versions stay at `0.1.0` or bump only for breaking API changes |
| Git tags `platform-v*` / `web-v*` | Stop creating — no more tag-triggered workflows |
| GitHub Releases | Stop creating — no more `release: [published]` triggers |
| CHANGELOGs with `[0.1.0]`, `[0.2.0]` sections | Keep `[Unreleased]` only — continuous log, no version sections |
| SHA-based image tags for releases | Commit SHA tags for *all* builds (staging + production use same SHA) |
| `infra/flux/production/kustomization.yaml` pointing to release tags | Points to `main` branch or latest SHA directly |

### 3. CI/CD Pipeline Changes

#### Current Flow:
```
main push → build staging image (tag: staging) → deploy to staging
release tag → build release image (tag: platform-v0.1.0) → deploy to production
```

#### New Flow:
```
main push → build image (tag: <commit-sha>) → deploy to staging
                                         → deploy to production (gated or immediate)
```

**Key changes:**
- `platform-publish.yml` and `web-publish.yml`: Trigger on `push: branches: [main]` instead of `release: [published]`
- Tag images with commit SHA, not `staging` or version tags
- Staging and production use the **same image SHA**
- FluxCD watches `main` for both environments, or production is manually promoted via Flux sync

### 4. Phoenix + FlagSmith Integration

#### Option A: REST API (Recommended initially)
- Phoenix calls FlagSmith REST API on startup to fetch flag state
- Caches in ETS or application config
- `FluxVale.Features.enabled?(:new_dashboard)` reads from cache
- React calls `GET /api/features` which returns cached flag state

#### Option B: Elixir SDK
- Evaluate community FlagSmith Elixir SDK for quality
- If good, use SDK directly
- If not, fall back to REST API

### 5. React + FlagSmith Integration
- **Option A:** React SDK from FlagSmith — initialize with API key, wrap app in provider
- **Option B:** Custom hook that fetches from Phoenix `/api/features` — simpler, one less dependency
- **Recommendation:** Start with Option B (custom hook). If FlagSmith React SDK offers significant value (real-time updates, user targeting), migrate later.

### 6. CHANGELOGs in Trunk-Based

**Decision:** Keep app-level CHANGELOGs with **date-based sections** instead of version-based sections.

Why:
- Users (and future you) still need to know what changed and why
- Git history is too noisy for human-readable change summaries
- A single `[Unreleased]` section that grows forever is unreadable
- Date-based sections are natural in CD environments and easy to scan

**Format:**
- `[Unreleased]` — what's merged to `main` but not yet "cut"
- `[YYYY-MM-DD]` — deployed to production on that date
- This is **calendar versioning** (no semantic versions, no git tags)

**Workflow:**
1. Feature PRs add entries under `[Unreleased]`
2. When you decide to "cut a release" (arbitrary, e.g., weekly, or when a milestone ships), open a PR that moves `[Unreleased]` entries to a new `[YYYY-MM-DD]` section
3. This PR is purely a CHANGELOG edit — no version bumps, no tags
4. FluxCD already deployed everything; the CHANGELOG section is just for humans

**Example:**
```markdown
## [Unreleased]

### Added
- Magic link authentication flow (#9)

## [2026-05-23]

### Added
- Feature flag system via FlagSmith (#94)
- Dashboard with user session management (#11)

### Changed
- Deployment pipeline now uses commit SHA tags instead of version tags (#94)
- Production deploys directly from main instead of release tags (#94)
```

### 7. Migration Plan

**Phase 1: FlagSmith Infrastructure** (1-2 PRs)
1. K8s manifests for FlagSmith (Deployment, Service, IngressRoute, PVC, ConfigMap)
2. PostgreSQL instance for FlagSmith (could be a separate DB in the same PostgreSQL server, or a separate PostgreSQL StatefulSet)
3. Redis StatefulSet for caching
4. Verify FlagSmith UI accessible at `flags.fluxvale.io`

**Phase 2: App Integration** (1-2 PRs)
1. Phoenix: Add `FluxVale.Features` module with REST API client
2. Phoenix: Add `GET /api/features` endpoint
3. React: Add `useFeatureFlag` hook and `FeatureFlagsProvider`
4. Seed initial flags (e.g., `magic_link: true`)

**Phase 3: Pipeline Migration** (1 PR)
1. Update `platform-publish.yml` and `web-publish.yml` to trigger on `main` push, tag with SHA
2. Update `deploy-production.yml` to deploy from `main` instead of releases
3. Update `ci.yml` to remove release-specific logic
4. Update production Kustomization to use SHA tags or watch `main` branch
5. Remove version bump logic from quality gate skill

**Phase 4: Cleanup** (1 PR)
1. Delete GitHub Releases (or leave them as-is for historical reference)
2. Remove `[0.1.0]` sections from CHANGELOGs, collapse into `[Unreleased]`
3. Update documentation

## Validation

- [ ] FlagSmith UI accessible via `flags.fluxvale.io`
- [ ] FlagSmith API responds to health checks
- [ ] Phoenix can fetch and cache flag state from FlagSmith
- [ ] React conditionally renders based on flag state
- [ ] `main` push deploys to staging automatically
- [ ] Production deploys use same SHA as staging
- [ ] CI passes with all workflow changes
- [ ] CHANGELOGs updated with `[Unreleased]` only

## Open Questions

1. Should FlagSmith share the existing PostgreSQL server or get its own? (Sharing is simpler; separate is safer for schema isolation)
2. Should production deploy automatically on every `main` push, or require a manual FluxCD sync? (For solo dev, auto-deploy is fine; consider manual gate later)
3. Do we keep semantic versions in `mix.exs` / `package.json` at all? (Could keep `0.1.0` indefinitely, or bump only for API-breaking changes)
4. Should we use conventional commits to auto-generate changelog entries? (Overkill for solo dev; manual updates are fine)

## Completion

- **Status:** Partially Complete — Phases 1-2 done (Date-based changelogs + CI/CD transition)
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** PR #95 (changelog transition), PR #96 (CI/CD trunk-based transition)
- **Outcome:** Switched to date-based changelog format, updated quality-gate skill, and transitioned CI/CD from release-based to trunk-based deployment. FlagSmith deployment still pending.
