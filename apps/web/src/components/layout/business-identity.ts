/**
 * Business identity shown in the public footer and legal pages. Single source
 * of truth so swapping to a Registered Entity (LLC/Ltd/etc.) later is a
 * one-place edit.
 */
export const BUSINESS_IDENTITY = {
  legalName: "FluxVale",
  operatorName: "Terence Ponce",
  country: "Philippines",
  contactEmail: "hello@fluxvale.com",
  copyrightEmail: "copyright@fluxvale.com",
  abuseEmail: "abuse@fluxvale.com",
  websiteUrl: "https://fluxvale.com",
  githubUrl: "https://github.com/FluxVale/fluxvale",
} as const;
