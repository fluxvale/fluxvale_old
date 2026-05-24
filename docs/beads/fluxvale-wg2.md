# beads Epic: wg2 — Transition to trunk-based development with FlagSmith

## Goal
Deploy FlagSmith on the FluxVale cluster as a dogfooded app, integrate it with Phoenix and React, and transition the deployment pipeline from release-based to trunk-based.

## Context
We currently use independent app versioning (`platform-v*`, `web-v*`) with GitHub Releases and manual tag-based production deploys. We want to move to true trunk-based development where both staging and production deploy from `main`, with feature flags controlling rollout.

## Subtasks

- **fluxvale-dyu** — Planning and tracking task (parent task, now converted to tracking)
- **fluxvale-wg2.1** — Deploy FlagSmith on K8s cluster
- **fluxvale-wg2.2** — Integrate FlagSmith with Phoenix API
- **fluxvale-wg2.3** — Integrate FlagSmith with React SPA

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

**Format:**
- `[Unreleased]` — what's merged to `main` but not yet "cut"
- `[YYYY-MM-DD]` — deployed to production on that date
- This is **calendar versioning** (no semantic versions, no git tags)

**Workflow:**
1. Feature PRs add entries under `[Unreleased]`
2. When you decide to "cut a release" (arbitrary, e.g., weekly, or when a milestone ships), open a PR that moves `[Unreleased]` entries to a new `[YYYY-MM-DD]` section
3. This PR is purely a CHANGELOG edit — no version bumps, no tags
4. FluxCD already deployed everything; the CHANGELOG section is just for humans

### 7. Changelog Entries Are Discretionary

**Decision:** Not every PR needs a changelog entry. Only significant, user-facing changes.

**Rules:**
- Infrastructure changes (CI/CD, K8s, deploy scripts) — **excluded**
- App changes (user-facing) — **ask engineer**, offer recommendation
- Internal refactors, tests, tooling — **excluded** unless affecting user behavior

**Process:**
1. Agent evaluates: "Is this user-facing and significant?"
2. If unsure: "Do you think this is worth adding to the CHANGELOG?"
3. If yes: Add under current date section `[YYYY-MM-DD]`
4. If no: Skip it

## Validation

- [ ] FlagSmith UI accessible via `flags.fluxvale.io`
- [ ] FlagSmith API responds to health checks
- [ ] Phoenix can fetch and cache flag state from FlagSmith
- [ ] React conditionally renders based on flag state
- [ ] `main` push deploys to staging automatically
- [ ] Production deploys use same SHA as staging
- [ ] CI passes with all workflow changes
- [ ] CHANGELOGs updated with date-based sections

## Open Questions

1. Should FlagSmith share the existing PostgreSQL server or get its own? (Sharing is simpler; separate is safer for schema isolation)
2. Should production deploy automatically on every `main` push, or require a manual FluxCD sync? (For solo dev, auto-deploy is fine; consider manual gate later)
3. Do we keep semantic versions in `mix.exs` / `package.json` at all? (Could keep `0.1.0` indefinitely, or bump only for API-breaking changes)
4. Should we support per-user flags now, or defer that to FlagSmith migration?

## Completion

- **Status:** In Progress
- **Claimed at:** 2026-05-24
- **Closed at:** 
- **Merged via:** 
- **Outcome:** 
