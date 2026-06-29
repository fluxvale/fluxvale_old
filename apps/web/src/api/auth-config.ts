declare global {
  interface Window {
    __FLUXVALE_CONFIG__?: {
      AUTHENTIK_BASE_URL?: string;
      APP_DOMAIN?: string;
      AUTH_MODE?: string;
    };
  }
}

const runtimeConfig = typeof window !== "undefined" ? window.__FLUXVALE_CONFIG__ : undefined;

const AUTHENTIK_BASE_URL =
  runtimeConfig?.AUTHENTIK_BASE_URL ||
  import.meta.env.VITE_AUTHENTIK_BASE_URL ||
  "http://localhost:9000/application/o/fluxvale";

new URL(AUTHENTIK_BASE_URL);

export const isDevAuth =
  runtimeConfig?.AUTH_MODE === "dev" || import.meta.env.VITE_AUTH_MODE === "dev";

export const authentikUrls = {
  endSession: (postLogoutRedirectUri?: string) => {
    // AUTHENTIK_BASE_URL includes the OIDC application path
    // (e.g. https://id.fluxvale.com/application/o/fluxvale-staging),
    // so the end-session endpoint is a relative child of that path.
    const base = AUTHENTIK_BASE_URL.endsWith("/") ? AUTHENTIK_BASE_URL : `${AUTHENTIK_BASE_URL}/`;
    const url = new URL("end-session/", base);
    if (postLogoutRedirectUri) {
      url.searchParams.set("post_logout_redirect_uri", postLogoutRedirectUri);
    }
    return url.toString();
  },
};
