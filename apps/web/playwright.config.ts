import { defineConfig, devices } from "@playwright/test";

/**
 * Playwright browser-E2E config (fluxvale-64o.8).
 *
 * Runs alongside (not under) Vitest: this config's testDir is ./e2e, and
 * vitest.config.ts scopes Vitest to src/**, so the two suites never collide.
 *
 * Target: the per-PR Docker Compose stack (docker-compose.ci.yml), which brings
 * up Postgres + platform (:4000) + web (:3000 behind the CI nginx proxy). There
 * is no `webServer` block here — the stack is expected to already be up (the CI
 * job starts it before invoking Playwright, mirroring the Bruno smoke suite).
 */
export default defineConfig({
  testDir: "./e2e",
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: [["list"]],
  outputDir: "./test-results",
  use: {
    baseURL: process.env.PLAYWRIGHT_BASE_URL ?? "http://localhost:3000",
    trace: "retain-on-failure",
    screenshot: "only-on-failure",
  },
  projects: [
    {
      name: "chromium",
      use: { ...devices["Desktop Chrome"] },
    },
  ],
});
