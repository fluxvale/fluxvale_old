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
    expect(confirmButton).toHaveClass("bg-danger");
  });

  it("has correct ARIA attributes", () => {
    render(<ConfirmDialog {...defaultProps} />);

    const dialog = screen.getByRole("dialog");
    expect(dialog).toHaveAttribute("aria-modal", "true");
    // aria-labelledby / aria-describedby use stable useId() values (not hardcoded)
    // so multiple simultaneous instances don't produce colliding IDs. Verify the
    // attributes exist and resolve to real elements rather than asserting a literal.
    const labelledBy = dialog.getAttribute("aria-labelledby");
    expect(labelledBy).toBeTruthy();
    expect(document.getElementById(labelledBy!)).not.toBeNull();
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

  it("auto-focuses first button when dialog opens", async () => {
    render(<ConfirmDialog {...defaultProps} isOpen={true} />);

    // Wait for focus to be set in next animation frame
    await new Promise((resolve) => requestAnimationFrame(resolve));

    // First focusable element (Cancel button) should have focus
    const cancelButton = screen.getByText("Cancel");
    expect(document.activeElement).toBe(cancelButton);
  });

  it("traps focus within dialog on Tab key", async () => {
    const user = userEvent.setup();
    render(<ConfirmDialog {...defaultProps} isOpen={true} />);

    // Wait for initial focus
    await new Promise((resolve) => requestAnimationFrame(resolve));

    const cancelButton = screen.getByText("Cancel");
    const confirmButton = screen.getByText("Confirm");

    // Focus should start on cancel button
    expect(document.activeElement).toBe(cancelButton);

    // Tab to confirm button
    await user.tab();
    expect(document.activeElement).toBe(confirmButton);

    // Tab again should wrap back to cancel (focus trap)
    await user.tab();
    expect(document.activeElement).toBe(cancelButton);
  });

  it("traps focus within dialog on Shift+Tab", async () => {
    const user = userEvent.setup();
    render(<ConfirmDialog {...defaultProps} isOpen={true} />);

    // Wait for initial focus
    await new Promise((resolve) => requestAnimationFrame(resolve));

    const cancelButton = screen.getByText("Cancel");
    const confirmButton = screen.getByText("Confirm");

    // Move to confirm button
    await user.tab();
    expect(document.activeElement).toBe(confirmButton);

    // Shift+Tab should wrap back to cancel (focus trap)
    await user.keyboard("{Shift>}{Tab}{/Shift}");
    expect(document.activeElement).toBe(cancelButton);
  });

  it("restores previous focus when dialog closes", async () => {
    // Create a trigger button outside the dialog
    const triggerButton = document.createElement("button");
    triggerButton.textContent = "Trigger";
    document.body.appendChild(triggerButton);
    triggerButton.focus();

    const { unmount } = render(<ConfirmDialog {...defaultProps} isOpen={true} />);

    // Wait for dialog to take focus
    await new Promise((resolve) => requestAnimationFrame(resolve));
    expect(document.activeElement).not.toBe(triggerButton);

    // Close the dialog
    unmount();

    // Focus should return to trigger button
    expect(document.activeElement).toBe(triggerButton);

    // Cleanup
    document.body.removeChild(triggerButton);
  });
});
