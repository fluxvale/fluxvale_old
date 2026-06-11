/** Application configuration */
export const config = {
  domain:
    (typeof window !== "undefined" && window.__FLUXVALE_CONFIG__?.APP_DOMAIN) ||
    import.meta.env.VITE_APP_DOMAIN ||
    "fluxvale.dev",
} as const;
