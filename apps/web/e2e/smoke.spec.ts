import { test, expect } from "@playwright/test";

/**
 * FluxVale browser smoke suite (fluxvale-64o.8).
 *
 * Captures full-page screenshots of key routes against the per-PR Compose stack
 * (real platform + Postgres + web). The CI job uploads them as a durable
 * artifact AND inlines them into the PR description via GitHub user-attachments
 * so a reviewer can visually verify UI changes without checking out the branch.
 *
 * Auth: the Compose web image runs AUTH_MODE=dev (runtime /config.js), so the
 * dev-login path is live. Authenticated steps seed the session cookie by POSTing
 * /api/auth/dev-login through the page's request context (cookies are shared
 * with subsequent page.goto calls). Unauthenticated steps run in an isolated
 * test context (no cookie) to capture the public landing/login surfaces.
 *
 * Screenshots write to ./screenshots (gitignored); CI globs that directory.
 */

const SHOTS = "screenshots";

// Stable headings to wait for before screenshotting, so the page is visually
// settled instead of mid-render. Values come from the page components themselves.
const HEADINGS = {
  landing: /self-host your favorite apps/i,
  login: "Sign in",
  dashboard: "Welcome back!",
  pods: "Your Pods",
  createPod: "Create New Pod",
} as const;

test.describe("FluxVale smoke screenshots", () => {
  test("public surfaces (unauthenticated)", async ({ page }) => {
    // Fresh context → no session cookie → marketing landing page.
    await page.goto("/");
    await expect(page.getByRole("heading", { name: HEADINGS.landing })).toBeVisible();
    await page.screenshot({ path: `${SHOTS}/01-landing.png`, fullPage: true });

    // In dev-auth mode /login auto-redirects after dev-login, so the only
    // stable rendering of the login card is its captured-error state. The
    // error query param short-circuits the dev-login effect (login.tsx).
    await page.goto("/login?error=session_expired");
    await expect(page.getByRole("heading", { name: HEADINGS.login })).toBeVisible();
    await page.screenshot({ path: `${SHOTS}/02-login.png`, fullPage: true });
  });

  test("authenticated app surfaces", async ({ page }) => {
    // Seed the session cookie via the dev-login endpoint. The request context
    // shares cookies with page.goto, so subsequent navigations are authed.
    const loginRes = await page.request.post("/api/auth/dev-login");
    expect(loginRes.ok()).toBeTruthy();

    // Dashboard (root renders DashboardPage for authenticated users).
    await page.goto("/");
    await expect(page.getByRole("heading", { name: HEADINGS.dashboard })).toBeVisible();
    await page.screenshot({ path: `${SHOTS}/03-dashboard.png`, fullPage: true });

    // Provision a pod via the API so the list + detail screenshots have real
    // content (the seeded stack has clusters/catalog but no pods). Mirrors the
    // Bruno smoke job's create-pod path.
    const clustersRes = await page.request.get("/api/json/clusters");
    expect(clustersRes.ok()).toBeTruthy();
    const clusterId = (await clustersRes.json()).data?.[0]?.id;

    let podId: string | undefined;
    if (clusterId) {
      const createRes = await page.request.post("/api/json/pods", {
        headers: {
          "Content-Type": "application/vnd.api+json",
          Accept: "application/vnd.api+json",
        },
        data: {
          data: {
            type: "pod",
            attributes: {
              name: "Screenshot Smoke Pod",
              image: "nginx:alpine",
              port: 80,
              cluster_id: clusterId,
            },
          },
        },
      });
      podId = (await createRes.json().catch(() => null))?.data?.id;
    }

    // Pods list (shows the pod just created, or the empty state).
    await page.goto("/pods");
    await expect(page.getByRole("heading", { name: HEADINGS.pods })).toBeVisible();
    await page.screenshot({ path: `${SHOTS}/04-pods.png`, fullPage: true });

    // Create pod form.
    await page.goto("/pods/new");
    await expect(page.getByRole("heading", { name: HEADINGS.createPod })).toBeVisible();
    await page.screenshot({ path: `${SHOTS}/05-create-pod.png`, fullPage: true });

    // Pod detail (only if provisioning succeeded).
    if (podId) {
      await page.goto(`/pods/${podId}`);
      await expect(page.getByRole("heading", { name: "Screenshot Smoke Pod" })).toBeVisible();
      await page.screenshot({ path: `${SHOTS}/06-pod-detail.png`, fullPage: true });
    }
  });
});
