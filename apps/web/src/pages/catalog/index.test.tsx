import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor, fireEvent } from "@testing-library/react";
import { CatalogPage } from "./index";
import * as hooks from "@/api/hooks";
import * as auth from "@/features/auth";
import { createWrapper } from "@/test/utils";
import type { CatalogApp } from "@/api/catalog-types";

vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useApps: vi.fn(),
  };
});

vi.mock("@/features/auth", async () => {
  const actual = await vi.importActual<typeof import("@/features/auth")>("@/features/auth");
  return {
    ...actual,
    useRequireAuth: vi.fn(),
  };
});

// Mock useNavigate so the Install CTA navigation can be asserted without the
// routes config (which the test util does not wrap in QueryClientProvider).
const { mockNavigate } = vi.hoisted(() => ({ mockNavigate: vi.fn() }));
vi.mock("react-router-dom", async () => {
  const actual = await vi.importActual<typeof import("react-router-dom")>("react-router-dom");
  return { ...actual, useNavigate: () => mockNavigate };
});

const mockUser = {
  id: "user-1",
  email: "test@example.com",
  confirmed_at: "2026-05-04T12:00:00Z",
  last_sign_in_at: "2026-05-04T12:00:00Z",
};

const mockApps: CatalogApp[] = [
  {
    id: "app-1",
    name: "Nginx",
    slug: "nginx",
    tagline: "Web server",
    description: "High-performance web server and reverse proxy.",
    icon_url: null,
    source_url: "https://nginx.org",
    docs_url: "https://nginx.org/en/docs",
    inserted_at: "2026-05-04T12:00:00Z",
    updated_at: "2026-05-04T12:00:00Z",
    categoryId: "cat-web",
    category: {
      id: "cat-web",
      name: "Web Servers",
      slug: "web-servers",
      description: null,
      icon: null,
      inserted_at: "2026-05-04T12:00:00Z",
      updated_at: "2026-05-04T12:00:00Z",
    },
    // Newest-first (as resolveAppVersions sorts)
    appVersions: [
      {
        id: "v-nginx-2",
        version: "1.25",
        image: "nginx:1.25",
        port: 8080,
        default_cpu_cores: "0.5",
        default_memory_mb: 256,
        default_storage_gb: 0,
        default_env_vars: {},
        release_notes: null,
        published_at: "2026-06-01T00:00:00Z",
        inserted_at: "2026-06-01T00:00:00Z",
        updated_at: "2026-06-01T00:00:00Z",
      },
      {
        id: "v-nginx-1",
        version: "1.24",
        image: "nginx:1.24",
        port: 8080,
        default_cpu_cores: "0.5",
        default_memory_mb: 256,
        default_storage_gb: 0,
        default_env_vars: {},
        release_notes: null,
        published_at: "2026-05-01T00:00:00Z",
        inserted_at: "2026-05-01T00:00:00Z",
        updated_at: "2026-05-01T00:00:00Z",
      },
    ],
  },
  {
    id: "app-2",
    name: "PostgreSQL",
    slug: "postgresql",
    tagline: "Database",
    description: "Powerful open-source relational database.",
    icon_url: null,
    source_url: null,
    docs_url: null,
    inserted_at: "2026-05-04T12:00:00Z",
    updated_at: "2026-05-04T12:00:00Z",
    categoryId: "cat-db",
    category: {
      id: "cat-db",
      name: "Databases",
      slug: "databases",
      description: null,
      icon: null,
      inserted_at: "2026-05-04T12:00:00Z",
      updated_at: "2026-05-04T12:00:00Z",
    },
    appVersions: [
      {
        id: "v-pg-1",
        version: "16.0",
        image: "postgres:16",
        port: 5432,
        default_cpu_cores: "0.5",
        default_memory_mb: 512,
        default_storage_gb: 10,
        default_env_vars: {},
        release_notes: null,
        published_at: "2026-06-10T00:00:00Z",
        inserted_at: "2026-06-10T00:00:00Z",
        updated_at: "2026-06-10T00:00:00Z",
      },
    ],
  },
];

describe("CatalogPage", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mockNavigate.mockClear();

    vi.mocked(auth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
      isError: false,
      error: null,
    });
  });

  it("renders loading state", () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: undefined,
      isLoading: true,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    expect(document.querySelector(".animate-spin")).toBeInTheDocument();
  });

  it("renders the catalog grid with apps", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Nginx")).toBeInTheDocument();
      expect(screen.getByText("PostgreSQL")).toBeInTheDocument();
    });

    // Latest version badge (newest published_at) is rendered
    expect(screen.getByText("v1.25")).toBeInTheDocument();
    // Category derivation works: a "Web Servers" filter tab is rendered
    expect(screen.getByRole("tab", { name: "Web Servers" })).toBeInTheDocument();
  });

  it("renders empty state when catalog has no apps", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: [],
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("No apps in the catalog yet")).toBeInTheDocument();
    });
  });

  it("renders error state with retry button", async () => {
    const mockRefetch = vi.fn();
    vi.mocked(hooks.useApps).mockReturnValue({
      data: undefined,
      isLoading: false,
      isError: true,
      error: new Error("Failed to load catalog"),
      refetch: mockRefetch,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Failed to load catalog")).toBeInTheDocument();
    });

    const retryButton = screen.getByText("Retry");
    fireEvent.click(retryButton);
    expect(mockRefetch).toHaveBeenCalled();
  });

  it("displays page title and description", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByRole("heading", { name: "Catalog" })).toBeInTheDocument();
      expect(screen.getByText("Browse and deploy applications")).toBeInTheDocument();
    });
  });

  it("narrows results by search term", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => expect(screen.getByText("Nginx")).toBeInTheDocument());

    const search = screen.getByLabelText("Search apps");
    fireEvent.change(search, { target: { value: "postgres" } });

    expect(screen.getByText("PostgreSQL")).toBeInTheDocument();
    expect(screen.queryByText("Nginx")).not.toBeInTheDocument();
  });

  it("filters by category when a category tab is selected", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => expect(screen.getByText("Nginx")).toBeInTheDocument());

    // Both apps present initially
    expect(screen.getByText("PostgreSQL")).toBeInTheDocument();

    // Click the "Databases" category tab
    fireEvent.click(screen.getByRole("tab", { name: "Databases" }));

    expect(screen.getByText("PostgreSQL")).toBeInTheDocument();
    expect(screen.queryByText("Nginx")).not.toBeInTheDocument();
  });

  it("shows a no-matches state when search yields nothing", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => expect(screen.getByText("Nginx")).toBeInTheDocument());

    fireEvent.change(screen.getByLabelText("Search apps"), {
      target: { value: "zzz-nothing-matches" },
    });

    expect(screen.getByText("No apps match your search")).toBeInTheDocument();
    expect(screen.queryByText("Nginx")).not.toBeInTheDocument();
  });

  it("navigates to /pods/new when Install is clicked", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockApps,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useApps>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<CatalogPage />, { wrapper });

    await waitFor(() => expect(screen.getByText("Nginx")).toBeInTheDocument());

    fireEvent.click(screen.getAllByText("Install")[0]);

    expect(mockNavigate).toHaveBeenCalledWith("/pods/new");
  });
});
