import { useEffect, useCallback, useRef } from "react";
import { Button } from "@/components/ui/Button";
import { cn } from "@/lib/utils";

// Global counter for tracking open dialogs - prevents overflow clobbering
// when multiple dialogs are open simultaneously
let openDialogCount = 0;
let originalOverflow = "";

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
  const handleKeyDown = useCallback(
    (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        onCancel();
      }
    },
    [onCancel]
  );

  // Track if this dialog instance has incremented the counter
  const hasLockedRef = useRef(false);

  useEffect(() => {
    if (isOpen && !hasLockedRef.current) {
      // First dialog to open - save original overflow
      if (openDialogCount === 0) {
        originalOverflow = document.body.style.overflow;
      }
      openDialogCount++;
      hasLockedRef.current = true;
      document.addEventListener("keydown", handleKeyDown);
      document.body.style.overflow = "hidden";
    }

    return () => {
      document.removeEventListener("keydown", handleKeyDown);
      if (hasLockedRef.current) {
        openDialogCount--;
        hasLockedRef.current = false;
        // Only restore overflow when last dialog closes
        if (openDialogCount === 0) {
          document.body.style.overflow = originalOverflow;
        }
      }
    };
  }, [isOpen, handleKeyDown]);

  if (!isOpen) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      onClick={onCancel}
      role="dialog"
      aria-modal="true"
      aria-labelledby="confirm-dialog-title"
      aria-describedby="confirm-dialog-message"
    >
      {/* Backdrop */}
      <div className="absolute inset-0 bg-black/50 transition-opacity" />

      {/* Dialog */}
      <div
        className={cn(
          "relative bg-white rounded-lg shadow-xl max-w-md w-full p-6",
          "transform transition-all"
        )}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Title */}
        <h2 id="confirm-dialog-title" className="text-lg font-semibold text-gray-900 mb-2">
          {title}
        </h2>

        {/* Message */}
        <p id="confirm-dialog-message" className="text-sm text-gray-600 mb-6">
          {message}
        </p>

        {/* Error */}
        {error && (
          <div className="mb-4 p-3 bg-red-50 border border-red-200 rounded-md">
            <p className="text-sm text-red-700">{error}</p>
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
