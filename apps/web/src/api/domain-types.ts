/**
 * Manual type interfaces for the Domain resource.
 *
 * These types bridge the gap between the auto-generated OpenAPI types
 * (see `types.ts` → `domain` schema) and the shapes needed for hooks and
 * components. Mirrors the `pod-types.ts` convention.
 *
 * Backend resource: `apps/platform/lib/flux_vale/domains/infrastructure/resources/domain.ex`
 */

export type DomainStatus = "pending" | "verified" | "active" | "error";

export interface DomainAttributes {
  id: string;
  name: string;
  status: DomainStatus;
  certificate_secret_name: string | null;
  status_message: string | null;
  /** Pod ID this domain is attached to (exposed as an attribute, not a relationship). */
  pod_id: string | null;
  user_id: string | null;
  inserted_at: string;
  updated_at: string;
}

export interface CreateDomainPayload {
  name: string;
  pod_id: string;
}
