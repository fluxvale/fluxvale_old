import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { ConfirmDialog } from "./ConfirmDialog";

describe("ConfirmDialog", () => {
  const defaultProps = {
    isOpen: true,
    title: "Confirm Action",
    message: "Are you sure you want to proceed?",
    confirmLabel: "Confirm",
    onConfirm: vi.fn(),
    onCancel: vi.fn(),
  };

  it("renders when isOpen is true", () => {
    render(<ConfirmDialog {...defaultProps} />);

    expect(screen.getByText("Confirm Action")).toBeInTheDocument();
    expect(screen.getByText("Are you sure you want to proceed?")).toBeInTheDocument();
    expect(screen.getByText("Confirm")).toBeInTheDocument();
    expect(screen.getByText("Cancel")).toBeInTheDocument();
  });

  it("does not render when isOpen is false", () => {
    render(<ConfirmDialog {...defaultProps} isOpen={false} />);

    expect(screen.queryByText("Confirm Action")).not.toBeInTheDocument();
  });

  it("calls onConfirm when confirm button is clicked", async () => {
    const user = userEvent.setup();
    const onConfirm = vi.fn();

    render(<ConfirmDialog {...defaultProps} onConfirm={onConfirm} />);

    await user.click(screen.getByText("Confirm"));
    expect(onConfirm).toHaveBeenCalled();
  });

  it("calls onCancel when cancel button is clicked", async () => {
    const user = userEvent.setup();
    const onCancel = vi.fn();

    render(<ConfirmDialog {...defaultProps} onCancel={onCancel} />);

    await user.click(screen.getByText("Cancel"));
    expect(onCancel).toHaveBeenCalled();
  });

  it("calls onCancel when backdrop is clicked", async () => {
    const user = userEvent.setup();
    const onCancel = vi.fn();

    const { container } = render(<ConfirmDialog {...defaultProps} onCancel={onCancel} />);

    // Click on the backdrop (the outer div with fixed positioning)
    const backdrop = container.querySelector("div.fixed");
    if (backdrop) {
      await user.click(backdrop);
      expect(onCancel).toHaveBeenCalled();
    }
  });

  it("shows loading state when isLoading is true", () => {
    render(<ConfirmDialog {...defaultProps} isLoading={true} />);

    expect(screen.getByText("Processing...")).toBeInTheDocument();
  });

  it("disables buttons when isLoading is true", () => {
    render(<ConfirmDialog {...defaultProps} isLoading={true} />);

    const confirmButton = screen.getByText("Processing...");
    expect(confirmButton).toBeDisabled();

    const cancelButton = screen.getByText("Cancel");
    expect(cancelButton).toBeDisabled();
  });

  it("uses custom cancel label when provided", () => {
    render(<ConfirmDialog {...defaultProps} cancelLabel="Close" />);

    expect(screen.getByText("Close")).toBeInTheDocument();
  });

  it("renders with danger variant styling", () => {
    render(<ConfirmDialog {...defaultProps} confirmVariant="danger" />);

    const confirmButton = screen.getByText("Confirm");
    expect(confirmButton).toHaveClass("bg-red-600");
  });

  it("has correct ARIA attributes", () => {
    render(<ConfirmDialog {...defaultProps} />);

    const dialog = screen.getByRole("dialog");
    expect(dialog).toHaveAttribute("aria-modal", "true");
    expect(dialog).toHaveAttribute("aria-labelledby", "confirm-dialog-title");
  });

  it("handles multiple simultaneous dialogs without clobbering overflow", () => {
    // This test verifies the global counter prevents overflow clobbering
    // First dialog opens - sets overflow hidden
    const { unmount: unmount1 } = render(
      <ConfirmDialog {...defaultProps} isOpen={true} title="Dialog 1" />
    );
    expect(document.body.style.overflow).toBe("hidden");

    // Second dialog opens while first is still open - should still be hidden
    const { unmount: unmount2 } = render(
      <ConfirmDialog {...defaultProps} isOpen={true} title="Dialog 2" />
    );
    expect(document.body.style.overflow).toBe("hidden");

    // First dialog closes - should still be hidden (second dialog is open)
    unmount1();
    expect(document.body.style.overflow).toBe("hidden");

    // Second dialog closes - should restore original overflow
    unmount2();
    expect(document.body.style.overflow).toBe("");
  });

  it("restores original overflow when single dialog closes", () => {
    // Set initial overflow
    document.body.style.overflow = "scroll";

    const { unmount } = render(<ConfirmDialog {...defaultProps} isOpen={true} />);
    expect(document.body.style.overflow).toBe("hidden");

    unmount();
    expect(document.body.style.overflow).toBe("scroll");

    // Reset for other tests
    document.body.style.overflow = "";
  });
});
