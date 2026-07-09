// Components
export { DomainStatusBadge } from "./components/DomainStatusBadge";
export { AddDomainDialog } from "./components/AddDomainDialog";
export { DomainRow } from "./components/DomainRow";
export { DomainCard } from "./components/DomainCard";

// Hooks (re-exported from the API layer for feature-level consistency)
export {
  useDomains,
  useCreateDomain,
  useVerifyDomain,
  useDeleteDomain,
  type UseDomainsOptions,
} from "./hooks";
