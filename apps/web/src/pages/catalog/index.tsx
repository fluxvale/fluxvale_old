import { useMemo, useState } from "react";
import { useNavigate } from "react-router-dom";
import { Search, Store } from "lucide-react";
import { useRequireAuth } from "@/features/auth";
import { useApps, usePods } from "@/api/hooks";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { Spinner } from "@/components/ui/Spinner";
import { Button } from "@/components/ui/Button";
import { Alert } from "@/components/ui/Alert";
import { EmptyState } from "@/components/ui/EmptyState";
import { PageHeader } from "@/components/ui/PageHeader";
import { Input } from "@/components/ui/Input";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/Tabs";
import { AppCatalogCard } from "@/components/ui/AppCatalogCard";
import { appToCatalogItem, buildInstalledState } from "./adapter";

const ALL_CATEGORY = "all";

export function CatalogPage() {
  useRequireAuth();
  const navigate = useNavigate();

  const { data: apps, isLoading, error, refetch } = useApps();
  // Pods drive the "installed" state. Fail-safe: any error/loading on pods
  // leaves installed=false so the catalog is never blocked on pod data.
  const { data: pods } = usePods();

  const [query, setQuery] = useState("");
  const [activeCategory, setActiveCategory] = useState<string>(ALL_CATEGORY);

  const installedState = useMemo(() => buildInstalledState(apps ?? [], pods ?? []), [apps, pods]);

  // Derive category filter tabs from the apps that actually exist — avoids
  // showing empty categories as filter options.
  const filterCategories = useMemo(() => {
    const map = new Map<string, string>();
    for (const app of apps ?? []) {
      if (app.categoryId && app.category?.name) {
        map.set(app.categoryId, app.category.name);
      }
    }
    return Array.from(map, ([id, name]) => ({ id, name })).sort((a, b) =>
      a.name.localeCompare(b.name)
    );
  }, [apps]);

  const filteredApps = useMemo(() => {
    const q = query.trim().toLowerCase();
    return (apps ?? []).filter((app) => {
      const matchesQuery =
        !q ||
        app.name.toLowerCase().includes(q) ||
        (app.tagline ?? "").toLowerCase().includes(q) ||
        (app.description ?? "").toLowerCase().includes(q);
      const matchesCategory = activeCategory === ALL_CATEGORY || app.categoryId === activeCategory;
      return matchesQuery && matchesCategory;
    });
  }, [apps, query, activeCategory]);

  if (isLoading) {
    return (
      <AuthenticatedLayout>
        <main className="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">
          <div className="flex items-center justify-center py-12">
            <Spinner size="lg" />
          </div>
        </main>
      </AuthenticatedLayout>
    );
  }

  if (error) {
    return (
      <AuthenticatedLayout>
        <main className="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">
          <Alert variant="danger" title="Failed to load catalog">
            <p className="mb-4">There was an error loading the app catalog. Please try again.</p>
            <Button variant="danger" onClick={() => refetch()}>
              Retry
            </Button>
          </Alert>
        </main>
      </AuthenticatedLayout>
    );
  }

  const catalogEmpty = !apps || apps.length === 0;

  return (
    <AuthenticatedLayout>
      <main className="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">
        <div className="mb-6">
          <PageHeader title="Catalog" description="Browse and deploy applications" />
        </div>

        {catalogEmpty ? (
          <EmptyState
            icon={<Store className="h-6 w-6" aria-hidden="true" />}
            title="No apps in the catalog yet"
            description="Once apps are added to the catalog, they'll appear here for one-click deploy."
          />
        ) : (
          <>
            {/* Filter bar */}
            <div className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <Input
                type="search"
                placeholder="Search apps…"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                leadingIcon={<Search className="h-4 w-4" aria-hidden="true" />}
                inputSize="md"
                className="sm:max-w-xs"
                aria-label="Search apps"
              />
              {filterCategories.length > 0 && (
                <Tabs
                  value={activeCategory}
                  onValueChange={setActiveCategory}
                  className="sm:ml-auto"
                >
                  <TabsList aria-label="Filter by category">
                    <TabsTrigger value={ALL_CATEGORY}>All</TabsTrigger>
                    {filterCategories.map((c) => (
                      <TabsTrigger key={c.id} value={c.id}>
                        {c.name}
                      </TabsTrigger>
                    ))}
                  </TabsList>
                </Tabs>
              )}
            </div>

            {filteredApps.length === 0 ? (
              <EmptyState
                icon={<Search className="h-6 w-6" aria-hidden="true" />}
                title="No apps match your search"
                description="Try a different search term or category filter."
              />
            ) : (
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
                {filteredApps.map((app) => {
                  const podId = installedState.appIdToPodId.get(app.id);
                  const installed = installedState.installedAppIds.has(app.id);
                  return (
                    <AppCatalogCard
                      key={app.id}
                      app={appToCatalogItem(app, installed)}
                      onInstall={(appId) => navigate(`/pods/new?app=${appId}`)}
                      onOpen={podId ? () => navigate(`/pods/${podId}`) : undefined}
                    />
                  );
                })}
              </div>
            )}
          </>
        )}
      </main>
    </AuthenticatedLayout>
  );
}
