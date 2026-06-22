# beads Task: 64o.8 — Playwright E2E smoke + per-PR screenshot artifacts

## Goal

Add a Playwright E2E smoke suite that screenshots key pages on every web-touching PR and uploads the screenshots as GitHub Actions artifacts with a link dropped in the PR — letting the reviewer visually verify UI changes without checking out the branch.

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Cheaper than video (`64o.1`) and lower maintenance — screenshots refresh trivially when flows change. Distinct from the existing Vitest unit/component tests (which don't produce visual artifacts and don't run a real browser).

Key pages to capture: Home, Login, Dashboard, Pod list, Create Pod, Pod detail. Runs against the PR's built web image (builds already happen per PR via `web-build.yml`).

## Decisions

- **Playwright alongside Vitest:** Separate config (`apps/web/playwright.config.ts`); Playwright is browser-E2E, Vitest stays unit/component. No coupling.
- **Screenshot mode:** Explicit `page.screenshot()` per key route (not `only-on-failure` — we want them every PR as a review aid).
- **Artifact upload:** `actions/upload-artifact@v4`, retained ~14 days. Comment on PR with artifact link (github-script or existing action).
- **Target:** Run against the PR build (web image from `web-build.yml`) — needs an ephemeral serve step in CI. Initial version can run against a `vite preview` of the built bundle for simplicity.
- **Dev-login path:** Use `VITE_AUTH_MODE=dev` to bypass Authentik in the smoke run.

## Scope Boundaries

- **In:** Playwright config, smoke spec for key pages, CI job, artifact upload + PR comment.
- **Out:** Video recording (`64o.1` covers that). Visual regression/diffing (defer). Cross-browser (Chromium only initially).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation)
- Reused by: `64o.1` (video — shares Playwright config)
- Web build: `.github/workflows/web-build.yml`
- Existing tests: `apps/web/src/pages/*.test.tsx` (Vitest, not browser)
- Dev-login: `apps/web/.env.local` `VITE_AUTH_MODE=dev` (see AGENTS.md)
- Playwright: https://playwright.dev/docs/screenshots

## Validation

- PRs touching `apps/web/**` produce a screenshots artifact viewable from the PR.
- PR comment (or check run) links to the artifact.
- Suite is green on a representative PR.

## Completion

- **Status:** Planning
- **Claimed at:** —
