# beads Task: 64o.8 — Playwright E2E smoke + per-PR screenshot artifacts

## Goal

Add a Playwright E2E smoke suite that screenshots key pages on every web-touching PR and uploads the screenshots as GitHub Actions artifacts with a link dropped in the PR — letting the reviewer visually verify UI changes without checking out the branch.

## Context

Phase-1 quick win in the Dev Verification Automation epic (`fluxvale-64o`). Gated by `64o.4`. Cheaper than video (`64o.1`) and lower maintenance — screenshots refresh trivially when flows change. Distinct from the existing Vitest unit/component tests (which don't produce visual artifacts and don't run a real browser).

Key pages to capture: Home, Login, Dashboard, Pod list, Create Pod, Pod detail. Runs against the PR's full-stack compose environment (`64o.9`) — real platform + Postgres behind a CI nginx proxy — so screenshots reflect the PR's actual UI **and** backend behavior, not a mocked frontend.

## Decisions

- **Playwright alongside Vitest:** Separate config (`apps/web/playwright.config.ts`); Playwright is browser-E2E, Vitest stays unit/component. No coupling.
- **Screenshot mode:** Explicit `page.screenshot()` per key route (not `only-on-failure` — we want them every PR as a review aid).
- **Artifact upload:** `actions/upload-artifact@v4`, retained ~14 days. Comment on PR with artifact link (github-script or existing action).
- **Target: the per-PR compose stack (`64o.9`)**, not `vite preview` + MSW. Playwright drives a real browser against `http://localhost:3000` (the compose web origin); the CI nginx config (`64o.9`) proxies `/api/` and `/auth/` to the compose platform. MSW is no longer needed — the real platform + Postgres serve real responses, so screenshots catch backend-driven regressions too.
- **Dev-login path:** `64o.9`'s runtime `/config.js` carries `AUTH_MODE=dev`, which `auth-config.ts` reads ahead of the build-time `VITE_AUTH_MODE`. The single built web image runs in dev-auth mode inside compose with no rebuild per variant.

## Scope Boundaries

- **In:** Playwright config, smoke spec for key pages, CI job, artifact upload + PR comment.
- **Out:** Video recording (`64o.1` covers that). Visual regression/diffing (defer). Cross-browser (Chromium only initially).

## References

- Parent epic: `fluxvale-64o`
- Depends on: `64o.4` (spike recommendation), `64o.9` (compose stack — provides the full-stack web+platform target + CI nginx proxy)
- Reused by: `64o.1` (video — shares Playwright config)
- Existing tests: `apps/web/src/pages/*.test.tsx` (Vitest, not browser)
- Dev-login: `POST /api/auth/dev-login`; runtime config via `apps/web/docker-entrypoint.sh` + `apps/web/src/api/auth-config.ts` (see `64o.9`)
- Playwright: https://playwright.dev/docs/screenshots

## Validation

- PRs touching `apps/web/**` produce a screenshots artifact viewable from the PR.
- Screenshots render against the compose stack (real platform data, not MSW fixtures).
- PR comment (or check run) links to the artifact.
- Suite is green on a representative PR.

## Completion

- **Status:** Planning
- **Claimed at:** —
