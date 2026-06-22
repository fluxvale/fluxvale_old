import type { CatalogApp } from "@/api/catalog-types";
import type { PodWithRelationships } from "@/api/pod-types";
import type { AppCatalogItem } from "@/components/ui/AppCatalogCard";

export interface InstalledState {
  installedAppIds: Set<string>;
  appIdToPodId: Map<string, string>;
}

/**
 * Adapt a Catalog app (with resolved Category + AppVersions) to the shape the
 * presentational AppCatalogCard expects. `license`/`stars` are intentionally
 * omitted — they have no backend source yet. The latest AppVersion (newest
 * `published_at`) becomes the version badge; `useApps` already sorts versions
 * newest-first.
 *
 * `installed` flips the card CTA from "Install" to "Open"; derive it via
 * {@link buildInstalledState}.
 */
export function appToCatalogItem(app: CatalogApp, installed = false): AppCatalogItem {
  const latest = app.appVersions?.[0];
  return {
    id: app.id,
    name: app.name,
    category: app.category?.name ?? "Uncategorized",
    description: app.description ?? app.tagline ?? "",
    version: latest?.version,
    installed,
  };
}

/**
 * Derive the "installed" state for catalog apps from the user's Pods by joining
 * through `app_version_id`. A pod's `appVersionId` is resolved to the owning
 * app via `apps[*].appVersions[*].id`. When multiple pods map to the same app,
 * the most recently `inserted_at` pod wins as the "Open" target.
 *
 * Pods lacking an `appVersionId` (manually created pods) are ignored.
 */
export function buildInstalledState(
  apps: CatalogApp[],
  pods: PodWithRelationships[]
): InstalledState {
  // Map appVersionId -> appId for the join.
  const versionToApp = new Map<string, string>();
  for (const app of apps) {
    for (const version of app.appVersions ?? []) {
      versionToApp.set(version.id, app.id);
    }
  }

  // Group pods by owning app, tracking the most recently inserted pod per app.
  const latestPodByApp = new Map<string, { podId: string; insertedAt: string }>();
  for (const pod of pods) {
    const appId = pod.appVersionId ? versionToApp.get(pod.appVersionId) : undefined;
    if (!appId) continue;
    const incumbent = latestPodByApp.get(appId);
    // Deterministic: newest inserted_at wins, tie-break by pod id so the
    // result is stable regardless of the pods endpoint's iteration order.
    if (
      !incumbent ||
      pod.inserted_at > incumbent.insertedAt ||
      (pod.inserted_at === incumbent.insertedAt && pod.id > incumbent.podId)
    ) {
      latestPodByApp.set(appId, { podId: pod.id, insertedAt: pod.inserted_at });
    }
  }

  const installedAppIds = new Set<string>(latestPodByApp.keys());
  const appIdToPodId = new Map<string, string>();
  for (const [appId, { podId }] of latestPodByApp) {
    appIdToPodId.set(appId, podId);
  }

  return { installedAppIds, appIdToPodId };
}
