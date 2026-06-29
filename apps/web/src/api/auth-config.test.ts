import { describe, it, expect, vi, afterEach } from "vitest";

describe("authentikUrls", () => {
  afterEach(() => {
    delete window.__FLUXVALE_CONFIG__;
    vi.resetModules();
  });

  it("generates end-session URL without redirect", async () => {
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toMatch(/\/application\/o\/[\w-]+\/end-session\/$/);
    expect(url).not.toContain("post_logout_redirect_uri");
  });

  it("generates end-session URL with post_logout_redirect_uri", async () => {
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession("http://localhost:3000/");
    expect(url).toMatch(/\/application\/o\/[\w-]+\/end-session\/\?/);
    expect(url).toContain("post_logout_redirect_uri=http%3A%2F%2Flocalhost%3A3000%2F");
  });

  it("appends end-session/ relative to the AUTHENTIK_BASE_URL app path", async () => {
    window.__FLUXVALE_CONFIG__ = {
      AUTHENTIK_BASE_URL: "https://auth.example.com/application/o/my-app",
      APP_DOMAIN: "example.com",
    };

    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toBe("https://auth.example.com/application/o/my-app/end-session/");
  });

  it("handles AUTHENTIK_BASE_URL with trailing slash", async () => {
    window.__FLUXVALE_CONFIG__ = {
      AUTHENTIK_BASE_URL: "https://auth.example.com/application/o/my-app/",
      APP_DOMAIN: "example.com",
    };

    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toBe("https://auth.example.com/application/o/my-app/end-session/");
  });
});

describe("isDevAuth", () => {
  afterEach(() => {
    delete window.__FLUXVALE_CONFIG__;
    vi.resetModules();
  });

  it("is true when runtime AUTH_MODE is 'dev'", async () => {
    window.__FLUXVALE_CONFIG__ = {
      AUTH_MODE: "dev",
    };

    const { isDevAuth } = await import("./auth-config");
    expect(isDevAuth).toBe(true);
  });

  it("is false when runtime AUTH_MODE is not set", async () => {
    const { isDevAuth } = await import("./auth-config");
    expect(isDevAuth).toBe(false);
  });
});
