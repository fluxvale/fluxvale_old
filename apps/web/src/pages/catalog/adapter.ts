import type { CatalogApp } from "@/api/catalog-types";
import type { AppCatalogItem } from "@/components/ui/AppCatalogCard";

/**
 * Adapt a Catalog app (with resolved Category + AppVersions) to the shape the
 * presentational AppCatalogCard expects. `installed`/`license`/`stars` are
 * intentionally omitted — they have no backend source yet (deploy flow lands
 * in fluxvale-deg.2). The latest AppVersion (newest `published_at`) becomes the
 * version badge; `useApps` already sorts versions newest-first.
 */
export function appToCatalogItem(app: CatalogApp): AppCatalogItem {
  const latest = app.appVersions?.[0];
  return {
    id: app.id,
    name: app.name,
    category: app.category?.name ?? "Uncategorized",
    description: app.description ?? app.tagline ?? "",
    version: latest?.version,
  };
}
