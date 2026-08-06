import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { DomainCard } from "./DomainCard";
import * as hooks from "@/api/hooks";
import type { DomainAttributes } from "@/api/domain-types";
import { createWrapper, createMockQuery } from "@/test/utils";

vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useDomains: vi.fn(),
  };
});

const mockDomain = (overrides: Partial<DomainAttributes> = {}): DomainAttributes => ({
  id: "dom-1",
  name: "myapp.example.com",
  status: "active",
  certificate_secret_name: null,
  status_message: null,
  pod_id: "pod-1",
  user_id: "user-1",
  inserted_at: "2026-07-09T12:00:00Z",
  updated_at: "2026-07-09T12:00:00Z",
  ...overrides,
});

describe("DomainCard", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  function mockUseDomains(data: DomainAttributes[] | undefined, isLoading = false) {
    vi.mocked(hooks.useDomains).mockReturnValue(
      createMockQuery<DomainAttributes[]>({ data, isLoading })
    );
  }

  it("renders the primary app URL", () => {
    mockUseDomains([]);
    render(<DomainCard podId="pod-1" subdomain="hidden-waterfall-4821" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByText("https://hidden-waterfall-4821.fluxvale.dev")).toBeInTheDocument();
  });

  it("renders the empty state when there are no custom domains", () => {
    mockUseDomains([]);
    render(<DomainCard podId="pod-1" subdomain="test-pod" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByText("No custom domains")).toBeInTheDocument();
  });

  it("renders existing custom domains", () => {
    mockUseDomains([mockDomain({ name: "shop.example.com", status: "active" })]);
    render(<DomainCard podId="pod-1" subdomain="test-pod" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByText("shop.example.com")).toBeInTheDocument();
    expect(screen.getByText("Active")).toBeInTheDocument();
  });

  it("opens the add-domain dialog when the button is clicked", async () => {
    const user = userEvent.setup();
    mockUseDomains([]);
    render(<DomainCard podId="pod-1" subdomain="test-pod" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: /add custom domain/i }));

    expect(screen.getByText("CNAME target")).toBeInTheDocument();
    expect(screen.getByPlaceholderText("myapp.example.com")).toBeInTheDocument();
  });

  it("disables the add button when the pod has no subdomain", () => {
    mockUseDomains([]);
    render(<DomainCard podId="pod-1" subdomain="" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByRole("button", { name: /add custom domain/i })).toBeDisabled();
  });

  it("shows a loading state while fetching domains", () => {
    mockUseDomains(undefined, true);
    render(<DomainCard podId="pod-1" subdomain="test-pod" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByText("Loading domains...")).toBeInTheDocument();
  });

  it("renders an error state with retry when the fetch fails", async () => {
    const refetch = vi.fn();
    vi.mocked(hooks.useDomains).mockReturnValue(
      createMockQuery<DomainAttributes[]>({
        data: undefined,
        isLoading: false,
        isError: true,
        isSuccess: false,
        status: "error",
        refetch,
      })
    );
    const user = userEvent.setup();

    render(<DomainCard podId="pod-1" subdomain="test-pod" />, {
      wrapper: createWrapper().wrapper,
    });

    expect(screen.getByText("Couldn't load custom domains.")).toBeInTheDocument();
    expect(screen.queryByText("No custom domains")).not.toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Retry" }));
    expect(refetch).toHaveBeenCalledTimes(1);
  });
});
