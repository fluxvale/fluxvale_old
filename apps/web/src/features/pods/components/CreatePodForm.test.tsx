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
        configurable_env_vars: {},
        release_notes: null,
        published_at: "2026-01-01T00:00:00Z",
        inserted_at: "2026-01-01T00:00:00Z",
        updated_at: "2026-01-01T00:00:00Z",
      },
    ],
  },
];

// Radix Select interaction: click the trigger to open, then click the option.
async function pickApp(user: Awaited<ReturnType<typeof userEvent.setup>>, name: RegExp) {
  await user.click(screen.getByLabelText(/Application/i));
  await user.click(await screen.findByRole("option", { name }));
}

function mockUseAppsWithCatalog() {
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);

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

    // Default mock for useApps (empty catalog)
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

  // --- Basic rendering ---

  it("renders form fields without image, port, or cluster dropdown", () => {
    renderWithProviders(<CreatePodForm />);

    expect(screen.getByLabelText(/Pod Name/i)).toBeInTheDocument();
    expect(screen.queryByLabelText(/Docker Image/i)).not.toBeInTheDocument();
    expect(screen.queryByLabelText(/Container Port/i)).not.toBeInTheDocument();
    expect(screen.queryByLabelText(/Cluster/i)).not.toBeInTheDocument();
  });

  it("renders the region picker with EU selected by default", () => {
    renderWithProviders(<CreatePodForm />);

    const euRadio = screen.getByRole("radio", { name: /EU/i });
    expect(euRadio).toBeChecked();
  });

  it("keeps EU selected and US disabled", () => {
    renderWithProviders(<CreatePodForm />);

    expect(screen.getByDisplayValue("us")).toBeDisabled();
    expect(screen.getByDisplayValue("eu")).toBeChecked();
    expect(screen.getByText("Soon")).toBeInTheDocument();
  });

  it("renders CPU cores slider with correct bounds", () => {
    renderWithProviders(<CreatePodForm />);

    const cpuSlider = screen.getByRole("slider", { name: /CPU cores/i });
    expect(cpuSlider).toHaveAttribute("aria-valuemin", "0.25");
    expect(cpuSlider).toHaveAttribute("aria-valuemax", "4");
  });

  // --- Catalog app required ---

  it("disables submit button when no app is selected", () => {
    renderWithProviders(<CreatePodForm />);

    const submitButton = screen.getByRole("button", { name: /Select an app/i });
    expect(submitButton).toBeDisabled();
  });

  it("renders catalog app picker populated with catalog apps", async () => {
    const user = userEvent.setup();
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Application/i));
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

  it("does not render a 'None (custom image)' option", async () => {
    const user = userEvent.setup();
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await user.click(screen.getByLabelText(/Application/i));
    expect(screen.queryByRole("option", { name: /None/i })).not.toBeInTheDocument();
  });

  // --- Prefill ---

  it("prefills resource fields when a catalog app is selected", async () => {
    const user = userEvent.setup();
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /WordPress/i);

    // Memory prefilled (512 MB)
    expect(screen.getByLabelText(/Memory/i)).toHaveTextContent("512 MB");
    // Storage prefilled (5 GB)
    expect(screen.getByLabelText(/Storage/i)).toHaveTextContent("5 GB");
    // Env var prefilled
    expect(screen.getByDisplayValue("WORDPRESS_DB_HOST")).toBeInTheDocument();
    expect(screen.getByDisplayValue("db")).toBeInTheDocument();
  });

  it("preselects app and prefills from ?app= query param on mount", async () => {
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm initialAppId="app-1" />);

    // Env var prefilled from AppVersion (Input element, easy to assert)
    await waitFor(() => {
      expect(screen.getByDisplayValue("WORDPRESS_DB_HOST")).toBeInTheDocument();
    });
    expect(screen.getByDisplayValue("db")).toBeInTheDocument();
  });

  it("does not preselect when ?app= refers to a non-existent app", () => {
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm initialAppId="does-not-exist" />);

    expect(screen.getByLabelText(/Application/i)).toHaveTextContent(/Select an application/i);
  });

  // --- Resource controls ---

  it("updates cpu_cores when the slider is moved", () => {
    renderWithProviders(<CreatePodForm />);

    const slider = screen.getByRole("slider");
    slider.focus();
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

  // --- Validation ---

  it("shows validation error for empty name", async () => {
    const user = userEvent.setup();
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /WordPress/i);
    // Name is empty — submit should show validation error
    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(screen.getByText(/Name is required/i)).toBeInTheDocument();
    });
  });

  it("shows 'Fix env var errors' submit label when env vars collide", async () => {
    const user = userEvent.setup();
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.type(keyInputs[0], "DUPLICATE");

    await user.click(screen.getByRole("button", { name: /Add environment variable/i }));

    const keyInputsAfter = screen.getAllByPlaceholderText("Key");
    await user.type(keyInputsAfter[1], "DUPLICATE");

    expect(screen.getByRole("button", { name: /Fix env var errors/i })).toBeInTheDocument();
  });

  // --- Error states ---

  it("shows loading state while submitting", () => {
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByRole("button", { name: /Creating/i })).toBeDisabled();
  });

  it("shows error message when creation fails", () => {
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText(/Creation failed/i)).toBeInTheDocument();
  });

  it("shows deploy error message when deployPod fails", () => {
    const deployError = new Error("Kubernetes deployment failed: namespace not found");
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

    expect(screen.getByText(/Kubernetes deployment failed/i)).toBeInTheDocument();
  });

  it("shows generic create error when error is not an Error instance", () => {
    vi.mocked(hooks.useCreatePod).mockReturnValue({
      mutateAsync: mockCreatePod,
      isPending: false,
      isError: true,
      error: "string error",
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);

    renderWithProviders(<CreatePodForm />);

    expect(screen.getByText(/Failed to create pod/i)).toBeInTheDocument();
  });

  it("shows generic deploy error when error is not an Error instance", () => {
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      isError: true,
      error: "deploy error string",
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

    expect(screen.getByText(/Failed to deploy pod/i)).toBeInTheDocument();
  });

  // --- Cancel ---

  it("navigates back to pods list when cancel is clicked", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const cancelButton = screen.getByRole("button", { name: /Cancel/i });
    await user.click(cancelButton);

    expect(mockNavigate).toHaveBeenCalledWith("/pods");
  });

  // --- Payload ---

  it("sends app_version_id and region (not image/port/cluster_id) in the payload", async () => {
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /WordPress/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "My WP");

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalledWith(
        expect.objectContaining({
          app_version_id: "ver-1",
          region: "eu",
        })
      );
    });

    const payload = mockCreateMutateAsync.mock.calls[0][0];
    expect(payload).not.toHaveProperty("image");
    expect(payload).not.toHaveProperty("port");
    expect(payload).not.toHaveProperty("cluster_id");
  });

  // --- Navigation flows ---

  it("navigates to pod detail on successful create and deploy", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-456" } });
    const mockDeployMutateAsync = vi.fn().mockResolvedValue(undefined);

    mockInvalidateQueries.mockClear();
    mockNavigate.mockClear();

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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /WordPress/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Test Pod");

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalled();
    });
    await waitFor(() => {
      expect(mockDeployMutateAsync).toHaveBeenCalledWith("pod-456");
    });
    await waitFor(() => {
      expect(mockNavigate).toHaveBeenCalledWith("/pods/pod-456");
    });
    await waitFor(() => {
      expect(mockInvalidateQueries).toHaveBeenCalledWith({ queryKey: ["pods"] });
    });
  });

  it("navigates to pod detail when deploy fails after successful create", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-123" } });
    const mockDeployMutateAsync = vi
      .fn()
      .mockRejectedValue(new Error("Kubernetes deployment failed"));

    mockInvalidateQueries.mockClear();
    mockNavigate.mockClear();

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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWithCatalog();

    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /WordPress/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Test Pod");

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalled();
    });
    await waitFor(() => {
      expect(mockDeployMutateAsync).toHaveBeenCalledWith("pod-123");
    });
    await waitFor(() => {
      expect(mockNavigate).toHaveBeenCalledWith("/pods/pod-123");
    });
    await waitFor(() => {
      expect(mockInvalidateQueries).toHaveBeenCalledWith({ queryKey: ["pods", "pod-123"] });
    });
  });

  // --- Configurable env vars schema (fluxvale-1pc.3) ---

  const schemaApp: CatalogApp = {
    id: "app-schema",
    name: "Mailer",
    slug: "mailer",
    tagline: null,
    description: null,
    icon_url: null,
    source_url: null,
    docs_url: null,
    inserted_at: "2026-01-01T00:00:00Z",
    updated_at: "2026-01-01T00:00:00Z",
    appVersions: [
      {
        id: "ver-schema",
        version: "1.0",
        image: "mailer:1.0",
        port: 25,
        default_cpu_cores: "0.5",
        default_memory_mb: 256,
        default_storage_gb: 0,
        default_env_vars: { TZ: "UTC" },
        configurable_env_vars: {
          // Post-boundary-parsed shape (string defaults) — the form consumes
          // already-parsed data; native-default coercion is covered in
          // configurable-env-vars.test.ts (parseConfigurableEnvVars).
          SMTP_HOST: { label: "SMTP Host", type: "string", required: true, default: "" },
          SMTP_PORT: { label: "SMTP Port", type: "integer", required: false, default: "587" },
          ENABLE_METRICS: { label: "Enable Metrics", type: "boolean", required: false },
        },
        release_notes: null,
        published_at: "2026-01-01T00:00:00Z",
        inserted_at: "2026-01-01T00:00:00Z",
        updated_at: "2026-01-01T00:00:00Z",
      },
    ],
  };

  function mockUseAppsWith(apps: CatalogApp[]) {
    vi.mocked(hooks.useApps).mockReturnValue({
      data: apps,
      isLoading: false,
      isPending: false,
      isError: false,
      isSuccess: true,
      isFetching: false,
      isStale: false,
      fetchStatus: "idle",
      refetch: vi.fn(),
      promise: Promise.resolve(apps),
    } as unknown as ReturnType<typeof hooks.useApps>);
  }

  it("renders the Configuration section when the selected app exposes a schema", async () => {
    const user = userEvent.setup();
    mockUseAppsWith([schemaApp]);
    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /Mailer/i);

    expect(screen.getByText("Configuration")).toBeInTheDocument();
    expect(screen.getByLabelText(/SMTP Host/)).toBeInTheDocument();
    expect(screen.getByLabelText(/SMTP Port/)).toBeInTheDocument();
    expect(screen.getByRole("switch", { name: /Enable Metrics/i })).toBeInTheDocument();
    // The free-form editor is still present for advanced/extras.
    expect(screen.getByText(/Advanced environment variables/i)).toBeInTheDocument();
    // Integer default is used as placeholder, not as a stored value.
    expect((screen.getByLabelText(/SMTP Port/) as HTMLInputElement).placeholder).toBe("587");
  });

  it("hides the Configuration section when the selected app has no schema", async () => {
    const user = userEvent.setup();
    mockUseAppsWith([schemaApp, mockCatalogApps[0]]);
    renderWithProviders(<CreatePodForm />);

    // Select the no-schema app (WordPress).
    await pickApp(user, /WordPress/i);

    expect(screen.queryByText("Configuration")).not.toBeInTheDocument();
    expect(screen.getByText("Environment Variables")).toBeInTheDocument();
  });

  it("re-enables submit after switching from a schema app to a no-schema app", async () => {
    const user = userEvent.setup();
    mockUseAppsWith([schemaApp, mockCatalogApps[0]]);
    renderWithProviders(<CreatePodForm />);

    // Schema app with a required field left empty -> submit disabled.
    await pickApp(user, /Mailer/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Switch Test");
    expect(screen.getByRole("button", { name: /Fill required fields/i })).toBeDisabled();

    // Switch to a no-schema app -> the leaked schema error must clear.
    await pickApp(user, /WordPress/i);
    expect(screen.queryByRole("button", { name: /Fill required fields/i })).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: /Create Pod/i })).toBeEnabled();
  });

  it("blocks submit when a required schema field is empty", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-x" } });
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWith([schemaApp]);
    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /Mailer/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Required Test");

    // SMTP_HOST (required) is still empty -> submit disabled.
    expect(screen.getByRole("button", { name: /Fill required fields/i })).toBeDisabled();

    await user.type(screen.getByLabelText(/SMTP Host/), "smtp.example.com");
    // Now the required field is satisfied -> submit enabled.
    expect(screen.getByRole("button", { name: /Create Pod/i })).toBeEnabled();
  });

  it("includes schema field values (and default_env_vars) in the create payload", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-y" } });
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWith([schemaApp]);
    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /Mailer/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Payload Test");
    await user.type(screen.getByLabelText(/SMTP Host/), "smtp.example.com");
    await user.click(screen.getByRole("switch", { name: /Enable Metrics/i }));

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalledWith(
        expect.objectContaining({
          app_version_id: "ver-schema",
          env_vars: expect.objectContaining({
            SMTP_HOST: "smtp.example.com",
            ENABLE_METRICS: "true",
            // default_env_vars are merged in alongside schema values.
            TZ: "UTC",
          }),
        })
      );
    });
  });

  it("keeps free-form extras alongside schema values in the payload", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-z" } });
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWith([schemaApp]);
    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /Mailer/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Extras Test");
    await user.type(screen.getByLabelText(/SMTP Host/), "smtp.example.com");
    // Add a free-form extra in the advanced env-vars section. The extras editor
    // already holds the non-schema default (TZ), so add a fresh row and fill it.
    await user.click(screen.getByRole("button", { name: /Add environment variable/i }));
    const keyInputs = screen.getAllByPlaceholderText("Key");
    const valueInputs = screen.getAllByPlaceholderText("Value");
    await user.type(keyInputs[keyInputs.length - 1], "EXTRA_VAR");
    await user.type(valueInputs[valueInputs.length - 1], "extra-value");

    await user.click(screen.getByRole("button", { name: /Create Pod/i }));

    await waitFor(() => {
      expect(mockCreateMutateAsync).toHaveBeenCalledWith(
        expect.objectContaining({
          env_vars: expect.objectContaining({
            SMTP_HOST: "smtp.example.com",
            EXTRA_VAR: "extra-value",
            TZ: "UTC",
          }),
        })
      );
    });
  });

  it("blocks submit when an extras key collides with a schema field", async () => {
    const user = userEvent.setup();
    const mockCreateMutateAsync = vi.fn().mockResolvedValue({ data: { id: "pod-z" } });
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
    } as unknown as ReturnType<typeof hooks.useCreatePod>);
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
    mockUseAppsWith([schemaApp]);
    renderWithProviders(<CreatePodForm />);

    await pickApp(user, /Mailer/i);
    await user.type(screen.getByLabelText(/Pod Name/i), "Collision Test");
    await user.type(screen.getByLabelText(/SMTP Host/), "smtp.example.com");

    // Type a schema field name (SMTP_HOST) into the Advanced extras editor.
    await user.click(screen.getByRole("button", { name: /Add environment variable/i }));
    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.type(keyInputs[keyInputs.length - 1], "SMTP_HOST");

    // The reserved-key error should surface and block submit.
    expect(await screen.findByText("Reserved key")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: /Fix env var errors/i })).toBeDisabled();

    // Submit must not have been called.
    expect(mockCreateMutateAsync).not.toHaveBeenCalled();
  });
});
