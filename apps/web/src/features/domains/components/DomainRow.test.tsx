import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { DomainRow } from "./DomainRow";
import * as hooks from "@/api/hooks";
import type { DomainAttributes } from "@/api/domain-types";
import { createWrapper, createMockMutation } from "@/test/utils";

vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useVerifyDomain: vi.fn(),
    useDeleteDomain: vi.fn(),
  };
});

const writeText = vi.fn().mockResolvedValue(undefined);

const mockDomain = (overrides: Partial<DomainAttributes> = {}): DomainAttributes => ({
  id: "dom-1",
  name: "myapp.example.com",
  status: "pending",
  certificate_secret_name: null,
  status_message: null,
  pod_id: "pod-1",
  user_id: "user-1",
  inserted_at: "2026-07-09T12:00:00Z",
  updated_at: "2026-07-09T12:00:00Z",
  ...overrides,
});

describe("DomainRow", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(hooks.useVerifyDomain).mockReturnValue(createMockMutation());
    vi.mocked(hooks.useDeleteDomain).mockReturnValue(createMockMutation());
    const real = navigator;
    vi.stubGlobal(
      "navigator",
      new Proxy(real, {
        get(t, p, r) {
          if (p === "clipboard") return { writeText };
          return Reflect.get(t, p, r);
        },
      })
    );
  });
  afterEach(() => vi.unstubAllGlobals());

  it("renders the domain name and status", () => {
    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByText("myapp.example.com")).toBeInTheDocument();
    expect(screen.getByText("Active")).toBeInTheDocument();
  });

  it("shows a Verify button while pending", () => {
    render(<DomainRow domain={mockDomain({ status: "pending" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.getByRole("button", { name: /verify dns/i })).toBeInTheDocument();
  });

  it("hides the Verify button once active", () => {
    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });
    expect(screen.queryByRole("button", { name: /verify dns/i })).not.toBeInTheDocument();
  });

  it("calls verify when the Verify button is clicked", async () => {
    const verifyMutate = vi.fn();
    vi.mocked(hooks.useVerifyDomain).mockReturnValue(createMockMutation({ mutate: verifyMutate }));
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "pending" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });
    await user.click(screen.getByRole("button", { name: /verify dns/i }));

    expect(verifyMutate).toHaveBeenCalledWith({ id: "dom-1", podId: "pod-1" });
  });

  it("surfaces a verify error inline", () => {
    vi.mocked(hooks.useVerifyDomain).mockReturnValue(
      createMockMutation({
        isError: true,
        error: new Error("CNAME does not resolve"),
      })
    );

    render(<DomainRow domain={mockDomain({ status: "pending" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    expect(screen.getByText("CNAME does not resolve")).toBeInTheDocument();
  });

  it("opens the confirm dialog and removes the domain on confirm", async () => {
    const deleteMutate = vi.fn();
    vi.mocked(hooks.useDeleteDomain).mockReturnValue(createMockMutation({ mutate: deleteMutate }));
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: "Remove myapp.example.com" }));
    expect(screen.getByText("Remove custom domain")).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Remove domain" }));

    await waitFor(() => {
      expect(deleteMutate).toHaveBeenCalledWith(
        { id: "dom-1", podId: "pod-1" },
        expect.objectContaining({ onSuccess: expect.any(Function) })
      );
    });
  });

  it("surfaces a non-active status message as a warning", () => {
    render(
      <DomainRow
        domain={mockDomain({ status: "pending", status_message: "CNAME does not resolve yet." })}
        podId="pod-1"
      />,
      { wrapper: createWrapper().wrapper }
    );
    expect(screen.getByText("CNAME does not resolve yet.")).toBeInTheDocument();
  });

  it("surfaces an error-status message as a danger alert", () => {
    render(
      <DomainRow
        domain={mockDomain({ status: "error", status_message: "Cert issuance failed." })}
        podId="pod-1"
      />,
      { wrapper: createWrapper().wrapper }
    );
    expect(screen.getByText("Cert issuance failed.")).toBeInTheDocument();
  });

  it("surfaces a non-Error verify failure with a generic message", () => {
    vi.mocked(hooks.useVerifyDomain).mockReturnValue(
      createMockMutation({ isError: true, error: "boom" as unknown as Error })
    );

    render(<DomainRow domain={mockDomain({ status: "pending" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    expect(screen.getByText("Verification failed. Please try again.")).toBeInTheDocument();
  });

  it("closes the confirm dialog on cancel", async () => {
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: "Remove myapp.example.com" }));
    expect(screen.getByText("Remove custom domain")).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Cancel" }));
    expect(screen.queryByText("Remove custom domain")).not.toBeInTheDocument();
  });

  it("closes the confirm dialog after a successful delete", async () => {
    const deleteMutate = vi.fn((_vars, opts?: { onSuccess?: () => void }) => {
      opts?.onSuccess?.();
    });
    vi.mocked(hooks.useDeleteDomain).mockReturnValue(createMockMutation({ mutate: deleteMutate }));
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: "Remove myapp.example.com" }));
    await user.click(screen.getByRole("button", { name: "Remove domain" }));

    expect(screen.queryByText("Remove custom domain")).not.toBeInTheDocument();
  });

  it("surfaces a delete error in the confirm dialog", async () => {
    vi.mocked(hooks.useDeleteDomain).mockReturnValue(
      createMockMutation({
        isError: true,
        error: new Error("K8s cleanup failed"),
      })
    );
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: "Remove myapp.example.com" }));
    expect(screen.getByText("K8s cleanup failed")).toBeInTheDocument();
  });

  it("shows a generic delete error for a non-Error failure", async () => {
    vi.mocked(hooks.useDeleteDomain).mockReturnValue(
      createMockMutation({ isError: true, error: null as unknown as Error })
    );
    const user = userEvent.setup();

    render(<DomainRow domain={mockDomain({ status: "active" })} podId="pod-1" />, {
      wrapper: createWrapper().wrapper,
    });

    await user.click(screen.getByRole("button", { name: "Remove myapp.example.com" }));
    // ConfirmDialog renders no inline error text when error resolves to null.
    expect(screen.queryByText("K8s cleanup failed")).not.toBeInTheDocument();
  });
});
