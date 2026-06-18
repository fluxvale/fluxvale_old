import { useEffect, useCallback, useId, useRef } from "react";
import { Button } from "@/components/ui/Button";
import { cn } from "@/lib/utils";

// Global counter for tracking open dialogs - prevents overflow clobbering
// when multiple dialogs are open simultaneously
let openDialogCount = 0;
let originalOverflow = "";

// Recovery mechanism: Reset state if count gets stuck (e.g., from error boundary)
// This prevents permanent scroll-lock if a dialog unmounts without cleanup
function recoverScrollLock() {
  if (openDialogCount < 0) {
    openDialogCount = 0;
  }
  if (openDialogCount === 0 && document.body.style.overflow === "hidden") {
    document.body.style.overflow = originalOverflow;
  }
}

interface ConfirmDialogProps {
  isOpen: boolean;
  title: string;
  message: string;
  confirmLabel: string;
  cancelLabel?: string;
  confirmVariant?: "primary" | "secondary" | "danger";
  onConfirm: () => void;
  onCancel: () => void;
  isLoading?: boolean;
  error?: string | null;
}

export function ConfirmDialog({
  isOpen,
  title,
  message,
  confirmLabel,
  cancelLabel = "Cancel",
  confirmVariant = "primary",
  onConfirm,
  onCancel,
  isLoading = false,
  error = null,
}: ConfirmDialogProps) {
  // Refs for focus management
  const dialogRef = useRef<HTMLDivElement>(null);
  const previousFocusRef = useRef<HTMLElement | null>(null);

  // Stable IDs for aria-labelledby / aria-describedby — avoid collisions
  // when multiple ConfirmDialog instances are open simultaneously.
  const titleId = useId();
  const messageId = useId();

  // Track if this dialog instance has incremented the counter
  const hasLockedRef = useRef(false);
  // Store the original overflow value for this instance
  const instanceOverflowRef = useRef("");

  // Get all focusable elements within the dialog
  const getFocusableElements = useCallback(() => {
    if (!dialogRef.current) return [];
    return Array.from(
      dialogRef.current.querySelectorAll<HTMLElement>(
        'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
      )
    ).filter((el) => !el.hasAttribute("disabled") && !el.getAttribute("aria-hidden"));
  }, []);

  // Handle keyboard navigation including focus trapping
  const handleKeyDown = useCallback(
    (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        onCancel();
        return;
      }

      // Focus trapping on Tab key
      if (e.key === "Tab" && dialogRef.current) {
        const focusableElements = getFocusableElements();
        if (focusableElements.length === 0) return;

        const firstElement = focusableElements[0];
        const lastElement = focusableElements[focusableElements.length - 1];
        const activeElement = document.activeElement;

        // Shift+Tab on first element -> wrap to last
        if (e.shiftKey && activeElement === firstElement) {
          e.preventDefault();
          lastElement.focus();
        }
        // Tab on last element -> wrap to first
        else if (!e.shiftKey && activeElement === lastElement) {
          e.preventDefault();
          firstElement.focus();
        }
      }
    },
    [onCancel, getFocusableElements]
  );

  useEffect(() => {
    // Recovery check on mount - handles edge cases from error boundaries
    recoverScrollLock();

    if (isOpen && !hasLockedRef.current) {
      // Save previously focused element to restore later
      previousFocusRef.current = document.activeElement as HTMLElement;

      // First dialog to open - save original overflow
      if (openDialogCount === 0) {
        originalOverflow = document.body.style.overflow;
      }
      instanceOverflowRef.current = originalOverflow;
      openDialogCount++;
      hasLockedRef.current = true;
      document.addEventListener("keydown", handleKeyDown);
      document.body.style.overflow = "hidden";

      // Focus first focusable element after dialog renders
      requestAnimationFrame(() => {
        const focusableElements = getFocusableElements();
        if (focusableElements.length > 0) {
          focusableElements[0].focus();
        }
      });
    }

    return () => {
      document.removeEventListener("keydown", handleKeyDown);
      if (hasLockedRef.current) {
        openDialogCount--;
        hasLockedRef.current = false;
        // Only restore overflow when last dialog closes
        if (openDialogCount <= 0) {
          openDialogCount = 0; // Prevent negative counts
          // Use this instance's captured overflow or fall back to global
          const overflowToRestore = instanceOverflowRef.current || originalOverflow;
          document.body.style.overflow = overflowToRestore;
        }
        // Restore previous focus
        if (previousFocusRef.current && typeof previousFocusRef.current.focus === "function") {
          previousFocusRef.current.focus();
        }
      }
    };
  }, [isOpen, handleKeyDown, getFocusableElements]);

  if (!isOpen) return null;

  return (
    <div
      ref={dialogRef}
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      onClick={onCancel}
      role="dialog"
      aria-modal="true"
      aria-labelledby={titleId}
      aria-describedby={messageId}
    >
      {/* Backdrop */}
      <div className="absolute inset-0 bg-black/50 transition-opacity" />

      {/* Dialog */}
      <div
        className={cn(
          "relative bg-surface rounded-lg shadow-xl max-w-md w-full p-6",
          "transform transition-all"
        )}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Title */}
        <h2 id={titleId} className="text-lg font-semibold text-content mb-2">
          {title}
        </h2>

        {/* Message */}
        <p id={messageId} className="text-sm text-content-muted mb-6">
          {message}
        </p>

        {/* Error */}
        {error && (
          <div className="mb-4 p-3 bg-danger/10 border border-danger/30 rounded-md">
            <p className="text-sm text-danger">{error}</p>
          </div>
        )}

        {/* Buttons */}
        <div className="flex items-center justify-end gap-3">
          <Button type="button" variant="ghost" size="sm" onClick={onCancel} disabled={isLoading}>
            {cancelLabel}
          </Button>
          <Button
            type="button"
            variant={confirmVariant}
            size="sm"
            onClick={onConfirm}
            isLoading={isLoading}
            loadingText="Processing..."
          >
            {confirmLabel}
          </Button>
        </div>
      </div>
    </div>
  );
}
