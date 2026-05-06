/** Application configuration */
export const config = {
  /** Domain suffix for pod subdomains */
  domain: import.meta.env.VITE_APP_DOMAIN || "fluxvale.dev",
} as const;
