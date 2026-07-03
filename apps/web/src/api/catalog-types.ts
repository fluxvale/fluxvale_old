import type { ConfigurableEnvVarSpec } from "./configurable-env-vars";

/**
 * Manual type interfaces for Catalog resources (Category, App, AppVersion).
 *
 * These types bridge the gap between the auto-generated OpenAPI types and the
 * shapes needed by the catalog UI. The generated `types.ts` does not currently
 * expose complete path schemas for the catalog domain (see client.ts note), so
 * these interfaces are hand-maintained — mirroring the `pod-types.ts` pattern.
 *
 * Attribute fields are snake_case to match the backend wire format; payload
 * types (when added) would be camelCase per existing convention.
 */

export interface CategoryAttributes {
  id: string;
  name: string;
  slug: string;
  description: string | null;
  icon: string | null;
  inserted_at: string;
  updated_at: string;
}

export interface AppAttributes {
  id: string;
  name: string;
  slug: string;
  tagline: string | null;
  description: string | null;
  icon_url: string | null;
  source_url: string | null;
  docs_url: string | null;
  inserted_at: string;
  updated_at: string;
}

export interface AppVersionAttributes {
  id: string;
  version: string;
  image: string;
  port: number;
  /** Decimal fields serialize as strings over JSON:API (see PodAttributes.cpu_cores). */
  default_cpu_cores: string;
  default_memory_mb: number;
  default_storage_gb: number;
  default_env_vars: Record<string, string>;
  /**
   * Schema of user-configurable env vars for this version. OpenAPI types this
   * as a generic map, so the value shape is hand-defined and parsed at the API
   * boundary — see `configurable-env-vars.ts`.
   */
  configurable_env_vars: Record<string, ConfigurableEnvVarSpec>;
  release_notes: string | null;
  published_at: string | null;
  inserted_at: string;
  updated_at: string;
}

/**
 * An App with its related Category and AppVersions resolved from the
 * JSON:API compound document's `included` array. `categoryId` mirrors the
 * `withRelationships` convention used for pods.
 */
export interface CatalogApp extends AppAttributes {
  categoryId?: string;
  category?: CategoryAttributes;
  appVersions?: AppVersionAttributes[];
}
