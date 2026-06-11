import { describe, it, expect, vi } from "vitest";

describe("authentikUrls", () => {
  it("generates end-session URL without redirect", async () => {
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toContain("/application/o/end-session/");
    expect(url).not.toContain("post_logout_redirect_uri");
  });

  it("generates end-session URL with post_logout_redirect_uri", async () => {
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession("http://localhost:3000/login");
    expect(url).toContain("/application/o/end-session/");
    expect(url).toContain("post_logout_redirect_uri=http%3A%2F%2Flocalhost%3A3000%2Flogin");
  });

  it("uses runtime config when window.__FLUXVALE_CONFIG__ is set", async () => {
    window.__FLUXVALE_CONFIG__ = {
      AUTHENTIK_BASE_URL: "https://auth.example.com",
      APP_DOMAIN: "example.com",
    };

    vi.resetModules();
    const { authentikUrls } = await import("./auth-config");
    const url = authentikUrls.endSession();
    expect(url).toContain("https://auth.example.com/application/o/end-session/");

    delete window.__FLUXVALE_CONFIG__;
  });
});
