import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { AddDomainDialog } from "./AddDomainDialog";
import * as hooks from "@/api/hooks";
import { createWrapper, createMockMutation } from "@/test/utils";

vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useCreateDomain: vi.fn(),
  };
});

describe("AddDomainDialog", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  function renderDialog(props?: Partial<React.ComponentProps<typeof AddDomainDialog>>) {
    const createMutate = vi.fn().mockResolvedValue(undefined);
    vi.mocked(hooks.useCreateDomain).mockReturnValue(
      createMockMutation({ mutateAsync: createMutate })
    );
    const utils = render(
      <AddDomainDialog
        isOpen={true}
        onOpenChange={vi.fn()}
        podId="pod-1"
        cnameTarget="test-pod.fluxvale.dev"
        {...props}
      />,
      { wrapper: createWrapper().wrapper }
    );
    return { ...utils, createMutate };
  }

  it("renders the CNAME target", () => {
    renderDialog();
    expect(screen.getByText("test-pod.fluxvale.dev")).toBeInTheDocument();
  });

  it("rejects an invalid domain name", async () => {
    const user = userEvent.setup();
    const { createMutate } = renderDialog();

    await user.type(screen.getByPlaceholderText("myapp.example.com"), "INVALID UPPER");
    await user.click(screen.getByRole("button", { name: "Add domain" }));

    expect(screen.getByText(/lowercase letters/i)).toBeInTheDocument();
    expect(createMutate).not.toHaveBeenCalled();
  });

  it("creates the domain and closes on submit", async () => {
    const user = userEvent.setup();
    const onOpenChange = vi.fn();
    const { createMutate } = renderDialog({ onOpenChange });

    await user.type(screen.getByPlaceholderText("myapp.example.com"), "shop.example.com");
    await user.click(screen.getByRole("button", { name: "Add domain" }));

    await waitFor(() =>
      expect(createMutate).toHaveBeenCalledWith({
        name: "shop.example.com",
        pod_id: "pod-1",
      })
    );
    expect(onOpenChange).toHaveBeenCalledWith(false);
  });

  it("resets the input and closes when Cancel is clicked", async () => {
    const user = userEvent.setup();
    const onOpenChange = vi.fn();
    renderDialog({ onOpenChange });

    await user.type(screen.getByPlaceholderText("myapp.example.com"), "shop.example.com");
    await user.click(screen.getByRole("button", { name: "Cancel" }));

    expect(onOpenChange).toHaveBeenCalledWith(false);
    // The dialog re-renders closed; the typed value is cleared by reset.
    expect(screen.queryByDisplayValue("shop.example.com")).not.toBeInTheDocument();
  });

  it("surfaces a create error inline", () => {
    vi.mocked(hooks.useCreateDomain).mockReturnValue(
      createMockMutation({
        isError: true,
        error: new Error("Domain already in use"),
      })
    );

    render(
      <AddDomainDialog
        isOpen={true}
        onOpenChange={vi.fn()}
        podId="pod-1"
        cnameTarget="test-pod.fluxvale.dev"
      />,
      { wrapper: createWrapper().wrapper }
    );

    expect(screen.getByText("Domain already in use")).toBeInTheDocument();
  });

  it("shows a generic message for a non-Error create failure", () => {
    vi.mocked(hooks.useCreateDomain).mockReturnValue(
      createMockMutation({ isError: true, error: "something broke" as unknown as Error })
    );

    render(
      <AddDomainDialog
        isOpen={true}
        onOpenChange={vi.fn()}
        podId="pod-1"
        cnameTarget="test-pod.fluxvale.dev"
      />,
      { wrapper: createWrapper().wrapper }
    );

    expect(screen.getByText("Failed to add domain. Please try again.")).toBeInTheDocument();
  });
});
