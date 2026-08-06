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
- **Inline screenshots into the PR description (not just a comment link):** each captured PNG is uploaded via GitHub's `user-attachments` endpoint (`POST https://uploads.github.com/user-attachments/assets?name=…&content_type=…&repository_id=…`, the same path the browser's drag-and-drop uses) to get a `user-attachments.githubusercontent.com` URL, then embedded into the PR body via `gh pr edit --body`. Editing the PR body via the API does **not** re-trigger CI (the `pull_request` `edited` activity type isn't enabled by default), sidestepping the merge-time CI-retrigger friction. The body rewrite is idempotent: it replaces a `<!-- fluxvale-screenshots -->` marker block each run.
  - **⚠️ Discovered constraint (CI run on this PR):** the undocumented `user-attachments` endpoint **rejects the default Actions `GITHUB_TOKEN`** (installation token → `HTTP 404 "Not Found"`), confirmed by reproducing the upload with a user-scoped `gh auth token` which returns `HTTP 201 {"url": ...}`. So inline is **gated behind an optional `SCREENSHOTS_TOKEN` secret** (a classic PAT with `repo` scope, or fine-grained with `contents:write` + `pull-requests:write`). When the secret is absent, the publish step no-ops gracefully and the reviewer falls back to the `pr-screenshots` artifact (visible on the Smoke Tests check run). Adding the secret lights up inline images with no code change. The earlier "needs no extra secret" assumption was wrong; the publish step is `continue-on-error` so a missing/bad token never fails the job — the durable artifact upload remains the source of truth.
- **Video is out of scope (deferred to `fluxvale-64o.1`):** recording the actual interaction (journey) is technically trivial now that Playwright is set up (`video: 'on'` + ffmpeg WebM→MP4, inline-able via the same `user-attachments` path since GitHub renders `<video>` in PR bodies). But it was explicitly deferred by the spike (`64o.4`). Per engineer decision, `.8` ships the harness with screenshots only; `.1` is a fast-follow that reuses `.8`'s config + upload machinery (un-defer it then).

### Implementation approach (grounded in current codebase state, 2026-08-06)

Both dependencies are merged and proven in CI, so `.8` is purely additive — no new infra to invent:

- **Reuse the existing `smoke-tests.yml` `validate-stack` job** (`smoke-tests.yml:12`). That job already: builds the compose stack (`docker compose up -d --build --wait`), waits for platform readiness on `:4000`, validates the web SPA serves on `:3000`, runs dev-login, resolves the seeded `eu-default` cluster, creates a smoke pod, then runs Bruno. Playwright slots in as new steps in the **same job** right after Bruno — the stack is up, seeded, and a real pod exists to screenshot. A separate job would needlessly rebuild the whole stack.
- **`continue-on-error: true` initially** — mirrors Bruno's "non-fatal until reliably green across PRs" (`smoke-tests.yml:91`); drop the guard once green on representative PRs.
- **Run from `apps/web`** with a local `playwright.config.ts`; `baseURL: http://localhost:3000`, Chromium-only, no `webServer` block (the compose stack is the target). Install browsers with `npx playwright install --with-deps chromium`.
- **Auth in-browser:** the web image runs `AUTH_MODE=dev` (compose env → runtime `/config.js` → `auth-config.ts`), so the Login page's dev-login button works through the real browser. No manual cookie injection needed (browser context persists the session cookie); fallback if needed is a direct `POST /api/auth/dev-login`.
- **Screenshots:** explicit `page.screenshot({ fullPage: true })` per route into `apps/web/playwright-report/screenshots/` (Playwright's default output tree), uploaded via `actions/upload-artifact@v4` (~14d retention).
- **PR comment:** optional step via `actions/github-script` posting the artifact URL. Ship the artifact upload first; the comment is a nice-to-have that can land in the same PR if straightforward.
- **Gating:** `ci.yml` already routes `docker-compose.ci.yml` + `bruno/**` changes to the smoke workflow; Playwright runs unconditionally within `smoke-tests.yml` (it's already a `workflow_call` invoked from `ci.yml`), so no new trigger logic is needed.

### Files this task adds/changes

- `apps/web/playwright.config.ts` (new)
- `apps/web/e2e/smoke.spec.ts` (new)
- `apps/web/package.json` + `package-lock.json` (`@playwright/test` devDep)
- `.github/workflows/smoke-tests.yml` (append Playwright steps + artifact upload)
- `.gitignore` (Playwright output dirs: `playwright-report/`, `test-results/`)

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
- Local repro: `docker compose -f docker-compose.ci.yml up -d --build --wait` then `cd apps/web && npx playwright test` produces the same screenshots.

## Completion

- **Status:** Closed
- **Claimed at:** 2026-08-06
- **Closed at:** 2026-08-06
- **Merged via:** PR #329
- **Outcome:** Added Playwright Chromium smoke suite capturing key routes against the per-PR Compose stack; screenshots upload as a durable artifact and inline into the PR description via GitHub user-attachments. Video deferred to fluxvale-64o.1.
