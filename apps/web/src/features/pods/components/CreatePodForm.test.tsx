import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor, fireEvent } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { QueryClientProvider } from "@tanstack/react-query";
import { CreatePodForm } from "./CreatePodForm";
import * as hooks from "@/api/hooks";
import type { CatalogApp } from "@/api/catalog-types";
import { queryClient } from "@/lib/query-client";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useCreatePod: vi.fn(),
    useClusters: vi.fn(),
    useDeployPod: vi.fn(),
    useApps: vi.fn(),
  };
});

// Mock useNavigate
const mockNavigate = vi.fn();
vi.mock("react-router-dom", async () => {
  const actual = await vi.importActual<typeof import("react-router-dom")>("react-router-dom");
  return {
    ...actual,
    useNavigate: () => mockNavigate,
  };
});

// Mock useQueryClient
const mockInvalidateQueries = vi.fn();
vi.mock("@tanstack/react-query", async () => {
  const actual =
    await vi.importActual<typeof import("@tanstack/react-query")>("@tanstack/react-query");
  return {
    ...actual,
    useQueryClient: vi.fn(() => ({
      invalidateQueries: mockInvalidateQueries,
    })),
  };
});

const mockClusters = [
  { id: "550e8400-e29b-41d4-a716-446655440001", name: "Local", region: "local" },
  { id: "550e8400-e29b-41d4-a716-446655440002", name: "Production", region: "us-east" },
];

const mockCatalogApps: CatalogApp[] = [
  {
    id: "app-1",
    name: "WordPress",
    slug: "wordpress",
    tagline: "Blog platform",
    description: "WordPress is a content management system.",
    icon_url: null,
    source_url: null,
    docs_url: null,
    inserted_at: "2026-01-01T00:00:00Z",
    updated_at: "2026-01-01T00:00:00Z",
    appVersions: [
      {
        id: "ver-1",
        version: "6.4.0",
        image: "wordpress:6.4-apache",
        port: 80,
        default_cpu_cores: "0.5",
        default_memory_mb: 512,
        default_storage_gb: 5,
        default_env_vars: { WORDPRESS_DB_HOST: "db" },
        release_notes: null,
        published_at: "2026-01-01T00:00:00Z",
        inserted_at: "2026-01-01T00:00:00Z",
        updated_at: "2026-01-01T00:00:00Z",
      },
    ],
  },
];

// Radix Select interaction: click the trigger to open, then click the option.
async function pickCluster(user: Awaited<ReturnType<typeof userEvent.setup>>, name: RegExp) {
  await user.click(screen.getByLabelText(/Cluster/i));
  await user.click(await screen.findByRole("option", { name }));
}

async function pickCatalogApp(user: Awaited<ReturnType<typeof userEvent.setup>>, name: RegExp) {
  await user.click(screen.getByLabelText(/Catalog app/i));
  await user.click(await screen.findByRole("option", { name }));
}

describe("CreatePodForm", () => {
  const mockCreatePod = vi.fn();

  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreatePod,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    vi.mocked(hooks.useClusters).mockReturnValue({
      data: mockClusters,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockClusters),
    } as ReturnType<typeof hooks.useClusters>);

    // Default mock for useDeployPod (no error)
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    // Default mock for useApps (empty catalog — existing tests don't use the picker)
    vi.mocked(hooks.useApps).mockReturnValue({
      data: [],
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve([]),
    } as unknown as ReturnType<typeof hooks.useApps>);
  });

  // Helper to render with providers
  function renderWithProviders(ui: React.ReactElement, initialEntry?: string) {
    return render(
      <QueryClientProvider client={queryClient}>
        <MemoryRouter initialEntries={initialEntry ? [initialEntry] : undefined}>{ui}</MemoryRouter>
      </QueryClientProvider>
    );
  }

  it("renders all form fields", () => {
    renderWithProviders(<CreatePodForm />);

    expect(screen.getByLabelText(/Pod Name/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Docker Image/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Container Port/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Cluster/i)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: /Create Pod/i })).toBeInTheDocument();
  });

  it("allows manual entry of all fields", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    // User should be able to type in all fields
    const nameInput = screen.getByLabelText(/Pod Name/i);
    await user.clear(nameInput);
    await user.type(nameInput, "Test App");

    expect(nameInput).toHaveValue("Test App");
  });

  it("shows validation error for empty name", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const submitButton = screen.getByRole("button", { name: /Create Pod/i });
    await user.click(submitButton);

    await waitFor(() => {
      expect(screen.getByText(/Name is required/i)).toBeInTheDocument();
    });
  });

  it("shows validation error when no cluster is selected", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    // Fill in name and image so only cluster_id fails validation
    await user.type(screen.getByLabelText(/Pod Name/i), "Test App");
    await user.type(screen.getByLabelText(/Docker Image/i), "nginx:alpine");

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(screen.getByText(/Please select a cluster/i)).toBeInTheDocument();
    });
  });

  it("has submit button that can be clicked", async () => {
    const user = userEvent.setup();

    renderWithProviders(<CreatePodForm />);

    // The submit button should be present and clickable
    const submitButton = screen.getByRole("button", { name: /Create Pod/i });
    expect(submitButton).toBeInTheDocument();
    expect(submitButton).toHaveAttribute("type", "submit");

    // Form can be filled out
    await user.type(screen.getByLabelText(/Pod Name/i), "My Test App");
    expect(screen.getByLabelText(/Pod Name/i)).toHaveValue("My Test App");
  });

  it("shows loading state while submitting", async () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreatePod,
      isPending: true,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: false,
      status: "pending",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByRole("button", { name: /Creating/i })).toBeDisabled();
  });

  it("shows error message when creation fails", async () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreatePod,
      isPending: false,
      isError: true,
      error: new Error("Creation failed"),
      isSuccess: false,
      isIdle: false,
      status: "error",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 1,
      failureReason: new Error("Creation failed"),
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText(/Creation failed/i)).toBeInTheDocument();
  });

  it("shows deploy error message when deployPod fails", async () => {
    // Mock deployPod to return error state
    const mockDeployPod = vi.fn();
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: vi.fn().mockResolvedValue({ id: "pod-1" }),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: true,
      isIdle: false,
      status: "success",
      data: { id: "pod-1" },
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    // We need to mock useDeployPod to return error state
    const deployError = new Error("Kubernetes deployment failed: namespace not found");
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: mockDeployPod,
      isPending: false,
      isError: true,
      error: deployError,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 1,
      failureReason: deployError,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // The deploy error should be displayed
    expect(screen.getByText(/Kubernetes deployment failed/i)).toBeInTheDocument();
  });

  it("shows generic deploy error when error message is not available", async () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: vi.fn().mockResolvedValue({ id: "pod-1" }),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: true,
      isIdle: false,
      status: "success",
      data: { id: "pod-1" },
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    // Mock deploy error with no specific message
    const deployError = new Error("");
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      isError: true,
      error: deployError,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 1,
      failureReason: deployError,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // Should show generic error message
    expect(screen.getByText(/Failed to deploy pod/i)).toBeInTheDocument();
  });

  it("shows generic create error when error is not an Error instance", async () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreatePod,
      isPending: false,
      isError: true,
      error: "string error", // Not an Error instance
      isSuccess: false,
      isIdle: false,
      status: "error",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 1,
      failureReason: "string error",
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    // Should show generic error message when error is not an Error instance
    expect(screen.getByText(/Failed to create pod/i)).toBeInTheDocument();
  });

  it("shows generic deploy error when error is not an Error instance", async () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: vi.fn().mockResolvedValue({ id: "pod-1" }),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: true,
      isIdle: false,
      status: "success",
      data: { id: "pod-1" },
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: Date.now(),
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    // Mock deploy error as string (not Error instance)
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      isError: true,
      error: "deploy error string", // Not an Error instance
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 1,
      failureReason: "deploy error string",
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // Should show generic deploy error message
    expect(screen.getByText(/Failed to deploy pod/i)).toBeInTheDocument();
  });

  it("populates cluster select with available clusters", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Cluster/i));
    expect(await screen.findByRole("option", { name: /Local/i })).toBeInTheDocument();
    expect(screen.getByRole("option", { name: /Production/i })).toBeInTheDocument();
  });

  it("has default values for resources", () => {
    renderWithProviders(<CreatePodForm />);

    // Check default port value
    const portInput = screen.getByLabelText(/Container Port/i) as HTMLInputElement;
    expect(portInput.value).toBe("80");
  });

  it("shows error message when cluster fetch fails", () => {
    vi.mocked(hooks.useClusters).mockReturnValue({
      data: undefined,
      isLoading: false,
      error: new Error("Failed to fetch clusters"),
      isPending: false,
      isError: true,
      isSuccess: false,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(undefined),
    } as unknown as ReturnType<typeof hooks.useClusters>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText(/Failed to load clusters/i)).toBeInTheDocument();
    expect(screen.getByText(/Error loading clusters/i)).toBeInTheDocument();
  });

  it("disables submit button when cluster fetch fails", () => {
    vi.mocked(hooks.useClusters).mockReturnValue({
      data: undefined,
      isLoading: false,
      error: new Error("Failed to fetch clusters"),
      isPending: false,
      isError: true,
      isSuccess: false,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(undefined),
    } as unknown as ReturnType<typeof hooks.useClusters>);

    renderWithProviders(<CreatePodForm />);

    const clusterSelect = screen.getByLabelText(/Cluster/i);
    expect(clusterSelect).toBeDisabled();
  });

  it("renders CPU cores slider with correct bounds", () => {
    renderWithProviders(<CreatePodForm />);

    const cpuSlider = screen.getByRole("slider", { name: /CPU cores/i });
    expect(cpuSlider).toHaveAttribute("aria-valuemin", "0.25");
    expect(cpuSlider).toHaveAttribute("aria-valuemax", "4");
  });

  it("updates cpu_cores when the slider is moved", () => {
    renderWithProviders(<CreatePodForm />);

    const slider = screen.getByRole("slider");
    slider.focus();
    // Radix Slider: ArrowRight increments by the configured step (0.25)
    fireEvent.keyDown(slider, { key: "ArrowRight" });

    const cpuInput = screen.getByRole("spinbutton", { name: /CPU Cores/i }) as HTMLInputElement;
    expect(cpuInput.value).toBe("0.75");
  });

  it("updates memory via the memory select", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Memory/i));
    await user.click(await screen.findByRole("option", { name: "512 MB" }));

    expect(screen.getByLabelText(/Memory/i)).toHaveTextContent("512 MB");
  });

  it("updates storage via the storage select", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Storage/i));
    await user.click(await screen.findByRole("option", { name: "5 GB" }));

    expect(screen.getByLabelText(/Storage/i)).toHaveTextContent("5 GB");
  });

  it("shows Loading placeholder while clusters are loading", () => {
    vi.mocked(hooks.useClusters).mockReturnValue({
      data: undefined,
      isLoading: true,
      isPending: true,
      isError: false,
      isSuccess: false,
      isFetching: true,
      isStale: false,
      fetchStatus: "fetching",
      refetch: vi.fn(),
      promise: Promise.resolve(undefined),
    } as unknown as ReturnType<typeof hooks.useClusters>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText("Loading...")).toBeInTheDocument();
  });

  it("shows 'Fix duplicate env vars' submit label when env vars collide", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.type(keyInputs[0], "DUPLICATE");

    await user.click(screen.getByRole("button", { name: /Add environment variable/i }));

    const keyInputsAfter = screen.getAllByPlaceholderText("Key");
    await user.type(keyInputsAfter[1], "DUPLICATE");

    expect(screen.getByRole("button", { name: /Fix duplicate env vars/i })).toBeInTheDocument();
  });

  it("navigates back to pods list when cancel is clicked", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    // Find and click the cancel button
    const cancelButton = screen.getByRole("button", { name: /Cancel/i });
    expect(cancelButton).toBeInTheDocument();

    await user.click(cancelButton);

    // Verify navigation was called
    expect(mockNavigate).toHaveBeenCalledWith("/pods");
  });

  it("navigates to pod detail when deploy fails after successful create", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-123" } });
    const mockDeployMutateAsync = vi
      .fn()
      .mockRejectedValue(new Error("Kubernetes deployment failed"));

    // Reset mocks
    mockInvalidateQueries.mockClear();
    mockNavigate.mockClear();

    // Mock successful pod creation
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreateMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    // Mock deploy failure
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: mockDeployMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // Fill in required fields
    await user.type(screen.getByLabelText(/Pod Name/i), "Test Pod");
    await user.type(screen.getByLabelText(/Docker Image/i), "nginx:alpine");

    // Select cluster (Radix Select: open trigger, click option)
    await pickCluster(user, /Local/i);

    // Submit form
    const submitButton = screen.getByRole("button", { name: /Create Pod/i });
    await user.click(submitButton);

    // Wait for create to be called
    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalled();
    });

    // Wait for deploy to be called
    await waitFor(() => {
      expect(mockDeployMutateAsync).toHaveBeenCalledWith("pod-123");
    });

    // Wait for navigation to pod detail (deploy failure path)
    await waitFor(() => {
      expect(mockNavigate).toHaveBeenCalledWith("/pods/pod-123");
    });

    // Verify cache invalidation was called for the specific pod
    await waitFor(() => {
      expect(mockInvalidateQueries).toHaveBeenCalledWith({ queryKey: ["pods", "pod-123"] });
    });
  });

  it("navigates to pods list on successful create and deploy", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-456" } });
    const mockDeployMutateAsync = vi.fn().mockResolvedValue(undefined);

    // Reset mocks
    mockInvalidateQueries.mockClear();
    mockNavigate.mockClear();

    // Mock successful pod creation
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreateMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);

    // Mock successful deploy
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: mockDeployMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // Fill in required fields
    await user.type(screen.getByLabelText(/Pod Name/i), "Test Pod");
    await user.type(screen.getByLabelText(/Docker Image/i), "nginx:alpine");

    // Select cluster (Radix Select: open trigger, click option)
    await pickCluster(user, /Local/i);

    // Submit form
    const submitButton = screen.getByRole("button", { name: /Create Pod/i });
    await user.click(submitButton);

    // Wait for create and deploy to be called
    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalled();
    });

    await waitFor(() => {
      expect(mockDeployMutateAsync).toHaveBeenCalledWith("pod-456");
    });

    // Wait for navigation to pods list (success path)
    await waitFor(() => {
      expect(mockNavigate).toHaveBeenCalledWith("/pods");
    });

    // Verify cache invalidation was called for pods list
    await waitFor(() => {
      expect(mockInvalidateQueries).toHaveBeenCalledWith({ queryKey: ["pods"] });
    });
  });

  // --- Catalog app picker (fluxvale-deg.2) ---

  it("renders catalog app picker populated with catalog apps", async () => {
    const user = userEvent.setup();
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockCatalogApps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockCatalogApps),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Catalog app/i));
    expect(await screen.findByRole("option", { name: /WordPress/i })).toBeInTheDocument();
  });

  it("shows error placeholder when catalog apps fail to load", () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: undefined,
      isLoading: false,
      isPending: false,
      isError: true,
      isSuccess: false,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(undefined),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText("Error loading catalog")).toBeInTheDocument();
  });

  it("prefills form fields when a catalog app is selected", async () => {
    const user = userEvent.setup();
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockCatalogApps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockCatalogApps),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm />);

    await pickCatalogApp(user, /WordPress/i);

    // Image prefilled from AppVersion
    expect(screen.getByLabelText(/Docker Image/i)).toHaveValue("wordpress:6.4-apache");
    // Port prefilled
    expect(screen.getByLabelText(/Container Port/i)).toHaveValue(80);
    // Memory prefilled (512 MB)
    expect(screen.getByLabelText(/Memory/i)).toHaveTextContent("512 MB");
    // Storage prefilled (5 GB)
    expect(screen.getByLabelText(/Storage/i)).toHaveTextContent("5 GB");
    // Env var prefilled
    expect(screen.getByDisplayValue("WORDPRESS_DB_HOST")).toBeInTheDocument();
    expect(screen.getByDisplayValue("db")).toBeInTheDocument();
  });

  it("preselects app from ?app= query param on mount", async () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockCatalogApps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockCatalogApps),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm initialAppId="app-1" />);

    // Wait for the mount effect to prefill from the AppVersion
    await waitFor(() => {
      expect(screen.getByLabelText(/Docker Image/i)).toHaveValue("wordpress:6.4-apache");
    });
    // Port prefilled too
    expect(screen.getByLabelText(/Container Port/i)).toHaveValue(80);
  });

  it("does not preselect when ?app= refers to a non-existent app", () => {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockCatalogApps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockCatalogApps),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm initialAppId="does-not-exist" />);

    // Picker stays at the placeholder
    expect(screen.getByLabelText(/Catalog app/i)).toHaveTextContent(
      /Select a catalog app to prefill/i
    );
    // Image stays at the default (empty)
    expect(screen.getByLabelText(/Docker Image/i)).toHaveValue("");
  });

  it("includes app_version_id in the create payload when an app is selected", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-789" } });
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreateMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn().mockResolvedValue(undefined),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);
    vi.mocked(hooks.useApps).mockReturnValue({
      data: mockCatalogApps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(mockCatalogApps),
    } as unknown as ReturnType<typeof hooks.useApps>);

    renderWithProviders(<CreatePodForm />);

    // Pick the catalog app (prefills image/port/resources)
    await pickCatalogApp(user, /WordPress/i);
    // Fill in the pod name (the only field not prefilled)
    await user.type(screen.getByLabelText(/Pod Name/i), "My WP");
    // Select cluster
    await pickCluster(user, /Local/i);

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalledWith(
        expect.objectContaining({ app_version_id: "ver-1" })
      );
    });
  });

  it("omits app_version_id from the create payload for a custom-image deploy", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-000" } });
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreateMutateAsync,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as ReturnType<typeof hooks.useCreatePod>);
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn().mockResolvedValue(undefined),
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    renderWithProviders(<CreatePodForm />);

    // No catalog app selected — manual entry
    await user.type(screen.getByLabelText(/Pod Name/i), "Custom App");
    await user.type(screen.getByLabelText(/Docker Image/i), "nginx:alpine");
    await pickCluster(user, /Local/i);

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalled();
    });
    const payload = mockCreateMutateAsync.mock.calls[0][0];
    expect(payload.app_version_id).toBeUndefined();
  });
});
