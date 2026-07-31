/**
 * Manual type interfaces for Pod and Cluster resources.
 *
 * These types bridge the gap between the auto-generated OpenAPI types
 * and the shapes needed for forms and components. The generated types.ts
 * is used as a reference contract; these manual interfaces provide
 * cleaner, component-friendly types.
 */

export type PodStatus =
  | "pending"
  | "deploying"
  | "starting"
  | "running"
  | "stopped"
  | "error"
  | "deleting";

/**
 * Statuses that represent an in-flight lifecycle transition. While any pod is
 * in one of these states, the UI keeps polling for status updates. Defined
 * here as the single source of truth so the list page, detail page, and hooks
 * layer cannot drift (a previous bug had three copies that diverged).
 */
export const TRANSITIONAL_POD_STATUSES: PodStatus[] = [
  "pending",
  "deploying",
  "starting",
  "deleting",
];

export interface PodAttributes {
  id: string;
  name: string;
  slug: string;
  image: string;
  port: number;
  subdomain: string;
  status: PodStatus;
  status_message: string | null;
  deployed_at: string | null;
  cpu_cores: string;
  memory_mb: number;
  storage_gb: number;
  env_vars: Record<string, string>;
  namespace: string | null;
  inserted_at: string;
  updated_at: string;
}

export interface PodWithRelationships extends PodAttributes {
  /** Cluster ID if the pod is associated with a cluster */
  clusterId?: string;
  /** User ID if the pod is associated with a user */
  userId?: string;
  /** AppVersion ID if the pod was deployed from a catalog app version */
  appVersionId?: string;
}

export interface CreatePodPayload {
  name: string;
  cpu_cores: number;
  memory_mb: number;
  storage_gb: number;
  region: string;
  env_vars?: Record<string, string>;
  app_version_id: string;
}

export interface UpdatePodPayload {
  name?: string;
  env_vars?: Record<string, string>;
}

export interface ClusterAttributes {
  id: string;
  name: string;
  region: string;
}
