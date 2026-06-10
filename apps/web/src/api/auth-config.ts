const AUTHENTIK_BASE_URL = import.meta.env.VITE_AUTHENTIK_BASE_URL || "http://localhost:9000";

new URL(AUTHENTIK_BASE_URL);

export const isDevAuth = import.meta.env.VITE_AUTH_MODE !== "oidc";

export const authentikUrls = {
  endSession: (postLogoutRedirectUri?: string) => {
    const url = new URL("/application/o/end-session/", AUTHENTIK_BASE_URL);
    if (postLogoutRedirectUri) {
      url.searchParams.set("post_logout_redirect_uri", postLogoutRedirectUri);
    }
    return url.toString();
  },
};
