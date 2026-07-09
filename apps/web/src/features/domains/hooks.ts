/**
 * Domain feature hooks
 *
 * Re-exports domain-related hooks from the API layer for feature-level
 * consistency. Follows the same pattern as features/pods/hooks.ts.
 */

export {
  useDomains,
  useCreateDomain,
  useVerifyDomain,
  useDeleteDomain,
  type UseDomainsOptions,
} from "@/api/hooks";
