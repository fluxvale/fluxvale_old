/**
 * Business identity shown in the public footer and legal pages. Single source
 * of truth so swapping to a Registered Entity (LLC/Ltd/etc.) later is a
 * one-place edit.
 *
 * TODO(bzf.9): confirm founder country before Dodo submission. Currently
 * inferred from "Stripe unavailable in PH" (bzf epic context).
 */
export const BUSINESS_IDENTITY = {
  legalName: "FluxVale",
  operatorName: "Terence Ponce",
  country: "Philippines",
  contactEmail: "hello@fluxvale.com",
  websiteUrl: "https://fluxvale.com",
  githubUrl: "https://github.com/FluxVale/fluxvale",
} as const;
