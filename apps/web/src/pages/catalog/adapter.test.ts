import { describe, it, expect } from "vitest";
import { appToCatalogItem, buildInstalledState } from "./adapter";
import type { CatalogApp } from "@/api/catalog-types";
import type { PodWithRelationships } from "@/api/pod-types";

function makeApp(overrides: Partial<CatalogApp> = {}): CatalogApp {
  return {
    id: "app-1",
    name: "Nginx",
    slug: "nginx",
    tagline: "Web server",
    description: "High-performance web server.",
    icon_url: null,
    source_url: null,
    docs_url: null,
    inserted_at: "2026-05-04T12:00:00Z",
    updated_at: "2026-05-04T12:00:00Z",
    categoryId: "cat-1",
    category: {
      id: "cat-1",
      name: "Web Servers",
      slug: "web-servers",
      description: null,
      icon: null,
      inserted_at: "2026-05-04T12:00:00Z",
      updated_at: "2026-05-04T12:00:00Z",
    },
    appVersions: [
      {
        id: "v-1",
        version: "1.25",
        image: "nginx:1.25",
        port: 8080,
        default_cpu_cores: "0.5",
        default_memory_mb: 256,
        default_storage_gb: 0,
        default_env_vars: {},
        configurable_env_vars: {},
        release_notes: null,
        published_at: "2026-06-01T00:00:00Z",
        inserted_at: "2026-06-01T00:00:00Z",
        updated_at: "2026-06-01T00:00:00Z",
      },
    ],
    ...overrides,
  };
}

function makePod(overrides: Partial<PodWithRelationships> = {}): PodWithRelationships {
  return {
    id: "pod-1",
    name: "my-nginx",
    slug: "my-nginx",
    image: "nginx:1.25",
    port: 8080,
    subdomain: "my-nginx",
    status: "running",
    status_message: null,
    deployed_at: null,
    cpu_cores: "0.5",
    memory_mb: 256,
    storage_gb: 0,
    env_vars: {},
    namespace: null,
    inserted_at: "2026-06-10T00:00:00Z",
    updated_at: "2026-06-10T00:00:00Z",
    appVersionId: "v-1",
    ...overrides,
  };
}

describe("appToCatalogItem", () => {
  it("maps core fields and latest version", () => {
    const item = appToCatalogItem(makeApp());
    expect(item.id).toBe("app-1");
    expect(item.name).toBe("Nginx");
    expect(item.category).toBe("Web Servers");
    expect(item.version).toBe("1.25");
    expect(item.installed).toBe(false);
  });

  it("falls back to tagline when description is missing", () => {
    const item = appToCatalogItem(makeApp({ description: null, tagline: "Just a tagline" }));
    expect(item.description).toBe("Just a tagline");
  });

  it("reflects the installed flag", () => {
    expect(appToCatalogItem(makeApp(), true).installed).toBe(true);
  });

  it("labels unknown category as Uncategorized", () => {
    const item = appToCatalogItem(makeApp({ category: undefined }));
    expect(item.category).toBe("Uncategorized");
  });
});

describe("buildInstalledState", () => {
  it("detects an installed app via app_version_id linkage", () => {
    const apps = [makeApp()];
    const pods = [makePod()];
    const state = buildInstalledState(apps, pods);

    expect(state.installedAppIds.has("app-1")).toBe(true);
    expect(state.appIdToPodId.get("app-1")).toBe("pod-1");
  });

  it("maps appId to the most recently inserted pod when multiple exist", () => {
    const apps = [makeApp()];
    const pods = [
      makePod({ id: "pod-old", inserted_at: "2026-06-01T00:00:00Z" }),
      makePod({ id: "pod-new", inserted_at: "2026-06-20T00:00:00Z" }),
      makePod({ id: "pod-mid", inserted_at: "2026-06-10T00:00:00Z" }),
    ];
    const state = buildInstalledState(apps, pods);

    expect(state.appIdToPodId.get("app-1")).toBe("pod-new");
  });

  it("tie-breaks deterministically by pod id when inserted_at is equal", () => {
    const apps = [makeApp()];
    const pods = [
      makePod({ id: "pod-a", inserted_at: "2026-06-10T00:00:00Z" }),
      makePod({ id: "pod-c", inserted_at: "2026-06-10T00:00:00Z" }),
      makePod({ id: "pod-b", inserted_at: "2026-06-10T00:00:00Z" }),
    ];
    const state = buildInstalledState(apps, pods);

    // Equal timestamps — highest pod id wins, regardless of input order.
    expect(state.appIdToPodId.get("app-1")).toBe("pod-c");
  });

  it("ignores pods without an app_version_id (manual deploys)", () => {
    const apps = [makeApp()];
    const pods = [makePod({ appVersionId: undefined })];
    const state = buildInstalledState(apps, pods);

    expect(state.installedAppIds.size).toBe(0);
  });

  it("ignores pods whose app_version_id does not belong to any catalog app", () => {
    const apps = [makeApp()];
    const pods = [makePod({ appVersionId: "v-unknown" })];
    const state = buildInstalledState(apps, pods);

    expect(state.installedAppIds.size).toBe(0);
  });

  it("returns empty state for empty inputs", () => {
    const state = buildInstalledState([], []);
    expect(state.installedAppIds.size).toBe(0);
    expect(state.appIdToPodId.size).toBe(0);
  });

  it("handles apps with no appVersions (undefined)", () => {
    const apps = [makeApp({ id: "app-bare", appVersions: undefined })];
    const pods = [makePod({ id: "pod-x", appVersionId: "v-missing" })];
    const state = buildInstalledState(apps, pods);

    expect(state.installedAppIds.size).toBe(0);
    expect(state.appIdToPodId.size).toBe(0);
  });

  it("handles multiple apps installed independently", () => {
    const apps = [
      makeApp({
        id: "app-a",
        appVersions: [
          {
            id: "v-a",
            version: "1.0",
            image: "a",
            port: 80,
            default_cpu_cores: "0.5",
            default_memory_mb: 128,
            default_storage_gb: 0,
            default_env_vars: {},
            configurable_env_vars: {},
            release_notes: null,
            published_at: null,
            inserted_at: "2026-01-01T00:00:00Z",
            updated_at: "2026-01-01T00:00:00Z",
          },
        ],
      }),
      makeApp({
        id: "app-b",
        appVersions: [
          {
            id: "v-b",
            version: "2.0",
            image: "b",
            port: 81,
            default_cpu_cores: "0.5",
            default_memory_mb: 128,
            default_storage_gb: 0,
            default_env_vars: {},
            configurable_env_vars: {},
            release_notes: null,
            published_at: null,
            inserted_at: "2026-01-01T00:00:00Z",
            updated_at: "2026-01-01T00:00:00Z",
          },
        ],
      }),
    ];
    const pods = [
      makePod({ id: "pod-a", appVersionId: "v-a" }),
      makePod({ id: "pod-b", appVersionId: "v-b" }),
    ];
    const state = buildInstalledState(apps, pods);

    expect(state.installedAppIds.has("app-a")).toBe(true);
    expect(state.installedAppIds.has("app-b")).toBe(true);
    expect(state.appIdToPodId.get("app-a")).toBe("pod-a");
    expect(state.appIdToPodId.get("app-b")).toBe("pod-b");
  });
});
