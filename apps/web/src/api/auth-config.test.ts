import { describe, it, expect, vi } from "vitest";

describe("authentikUrls", () => {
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

    vi.resetModules();
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toBe("https://auth.example.com/application/o/my-app/end-session/");

    delete window.__FLUXVALE_CONFIG__;
  });

  it("handles AUTHENTIK_BASE_URL with trailing slash", async () => {
    window.__FLUXVALE_CONFIG__ = {
      AUTHENTIK_BASE_URL: "https://auth.example.com/application/o/my-app/",
      APP_DOMAIN: "example.com",
    };

    vi.resetModules();
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toBe("https://auth.example.com/application/o/my-app/end-session/");

    delete window.__FLUXVALE_CONFIG__;
  });
});
