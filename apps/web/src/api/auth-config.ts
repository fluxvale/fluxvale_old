declare global {
  interface Window {
    __FLUXVALE_CONFIG__?: {
      AUTHENTIK_BASE_URL?: string;
      APP_DOMAIN?: string;
    };
  }
}

const runtimeConfig = typeof window !== "undefined" ? window.__FLUXVALE_CONFIG__ : undefined;

const AUTHENTIK_BASE_URL =
  runtimeConfig?.AUTHENTIK_BASE_URL ||
  import.meta.env.VITE_AUTHENTIK_BASE_URL ||
  "http://localhost:9000";

new URL(AUTHENTIK_BASE_URL);

export const isDevAuth = import.meta.env.VITE_AUTH_MODE === "dev";

export const authentikUrls = {
  endSession: (postLogoutRedirectUri?: string) => {
    const url = new URL("/application/o/end-session/", AUTHENTIK_BASE_URL);
    if (postLogoutRedirectUri) {
      url.searchParams.set("post_logout_redirect_uri", postLogoutRedirectUri);
    }
    return url.toString();
  },
};
