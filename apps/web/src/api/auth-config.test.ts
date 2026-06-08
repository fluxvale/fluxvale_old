import { describe, it, expect } from "vitest";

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
});
