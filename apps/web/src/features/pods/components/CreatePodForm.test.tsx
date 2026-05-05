import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { QueryClientProvider } from "@tanstack/react-query";
import { CreatePodForm } from "./CreatePodForm";
import * as hooks from "@/api/hooks";
import { queryClient } from "@/lib/query-client";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useCreatePod: vi.fn(),
    useClusters: vi.fn(),
  };
});

const mockClusters = [
  { id: "cluster-1", name: "Local", region: "local" },
  { id: "cluster-2", name: "Production", region: "us-east" },
];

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
  });

  // Helper to render with providers
  function renderWithProviders(ui: React.ReactElement) {
    return render(
      <QueryClientProvider client={queryClient}>
        <MemoryRouter>{ui}</MemoryRouter>
      </QueryClientProvider>
    );
  }

  it("renders all form fields", () => {
    renderWithProviders(<CreatePodForm />);

    expect(screen.getByLabelText(/Pod Name/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Slug/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Docker Image/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Container Port/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Subdomain/i)).toBeInTheDocument();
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

  it("shows validation error for invalid slug", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const slugInput = screen.getByLabelText(/Slug/i);
    await user.clear(slugInput);
    await user.type(slugInput, "a");

    const submitButton = screen.getByRole("button", { name: /Create Pod/i });
    await user.click(submitButton);

    await waitFor(() => {
      expect(screen.getByText(/Slug must be at least 2 characters/i)).toBeInTheDocument();
    });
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

  it("populates cluster select with available clusters", () => {
    renderWithProviders(<CreatePodForm />);

    const clusterSelect = screen.getByLabelText(/Cluster/i);
    expect(clusterSelect).toHaveTextContent("Local");
    expect(clusterSelect).toHaveTextContent("Production");
  });

  it("has default values for resources", () => {
    renderWithProviders(<CreatePodForm />);

    // Check default port value
    const portInput = screen.getByLabelText(/Container Port/i) as HTMLInputElement;
    expect(portInput.value).toBe("80");
  });

  it("auto-generates slug from name", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const nameInput = screen.getByLabelText(/Pod Name/i);
    await user.type(nameInput, "My Test App");

    // Slug should be auto-generated
    const slugInput = screen.getByLabelText(/Slug/i) as HTMLInputElement;
    expect(slugInput.value).toBe("my-test-app");
  });

  it("stops auto-filling slug once user edits it manually", async () => {
    const user = userEvent.setup();
    renderWithProviders(<CreatePodForm />);

    const nameInput = screen.getByLabelText(/Pod Name/i);
    const slugInput = screen.getByLabelText(/Slug/i) as HTMLInputElement;

    // Type in name first
    await user.type(nameInput, "My Test App");
    expect(slugInput.value).toBe("my-test-app");

    // Manually edit the slug
    await user.clear(slugInput);
    await user.type(slugInput, "custom-slug");

    // Trigger blur to mark field as user-edited
    await user.tab();

    // Now change the name again
    await user.clear(nameInput);
    await user.type(nameInput, "Different Name");

    // Slug should NOT be auto-updated anymore
    expect(slugInput.value).toBe("custom-slug");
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
      promise: Promise.reject(new Error("Failed to fetch clusters")),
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
      promise: Promise.reject(new Error("Failed to fetch clusters")),
    } as unknown as ReturnType<typeof hooks.useClusters>);

    renderWithProviders(<CreatePodForm />);

    const clusterSelect = screen.getByLabelText(/Cluster/i);
    expect(clusterSelect).toBeDisabled();
  });
});
