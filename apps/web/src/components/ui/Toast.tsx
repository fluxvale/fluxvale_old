import { cn } from "@/lib/utils";
import { createContext, useCallback, useContext, useRef, useState, type ReactNode } from "react";

interface ToastVariant {
  accent: string;
  icon?: ReactNode;
}

const variants: Record<ToastTone, ToastVariant> = {
  default: { accent: "border-border" },
  success: { accent: "border-success/50", icon: <span className="text-success">●</span> },
  warning: { accent: "border-warning/50", icon: <span className="text-warning">●</span> },
  danger: { accent: "border-danger/50", icon: <span className="text-danger">●</span> },
};

export type ToastTone = "default" | "success" | "warning" | "danger";

export interface ToastRecord {
  id: string;
  title?: ReactNode;
  description?: ReactNode;
  tone?: ToastTone;
  durationMs?: number;
  action?: { label: string; onClick: () => void };
}

interface ToastContextValue {
  toast: (t: Omit<ToastRecord, "id">) => string;
  dismiss: (id: string) => void;
  toasts: ToastRecord[];
}

const ToastContext = createContext<ToastContextValue | null>(null);

/**
 * Toast queue provider. Mount once near the app root (above the pages).
 * Use the `useToast()` hook in any descendant to push toasts.
 *
 * Renders the toast viewport (bottom-right, stacked) automatically —
 * no separate `<Toaster />` component to mount.
 */
export function ToastProvider({ children }: { children: ReactNode }) {
  const [toasts, setToasts] = useState<ToastRecord[]>([]);
  const timers = useRef<Map<string, ReturnType<typeof setTimeout>>>(new Map());

  const dismiss = useCallback((id: string) => {
    setToasts((cur) => cur.filter((t) => t.id !== id));
    const timer = timers.current.get(id);
    if (timer) {
      clearTimeout(timer);
      timers.current.delete(id);
    }
  }, []);

  const toast = useCallback(
    (t: Omit<ToastRecord, "id">) => {
      const id =
        typeof crypto !== "undefined" && "randomUUID" in crypto
          ? crypto.randomUUID()
          : `t-${Date.now()}-${Math.random().toString(36).slice(2)}`;
      const record: ToastRecord = { durationMs: 6000, ...t, id };
      setToasts((cur) => [...cur, record]);
      if (record.durationMs && record.durationMs > 0) {
        const timer = setTimeout(() => dismiss(id), record.durationMs);
        timers.current.set(id, timer);
      }
      return id;
    },
    [dismiss]
  );

  return (
    <ToastContext.Provider value={{ toast, dismiss, toasts }}>
      {children}
      <div
        role="region"
        aria-label="Notifications"
        className="pointer-events-none fixed bottom-4 right-4 z-[100] flex w-full max-w-sm flex-col gap-2"
      >
        {toasts.map((t) => {
          const v = variants[t.tone ?? "default"];
          return (
            <div
              key={t.id}
              role={t.tone === "danger" ? "alert" : "status"}
              className={cn(
                "pointer-events-auto flex items-start gap-3 rounded-md border bg-surface px-4 py-3 shadow-lg",
                "data-[state=open]:animate-in data-[state=closed]:animate-out",
                "slide-in-from-bottom-2 fade-in-0 duration-200",
                v.accent
              )}
            >
              {v.icon && <span className="mt-0.5 shrink-0 text-sm">{v.icon}</span>}
              <div className="flex-1 min-w-0">
                {t.title && <div className="text-sm font-medium text-content">{t.title}</div>}
                {t.description && <div className="text-sm text-content-muted">{t.description}</div>}
                {t.action && (
                  <button
                    type="button"
                    onClick={() => {
                      t.action?.onClick();
                      dismiss(t.id);
                    }}
                    className="mt-1.5 text-xs font-medium text-primary hover:underline"
                  >
                    {t.action.label}
                  </button>
                )}
              </div>
              <button
                type="button"
                aria-label="Dismiss"
                onClick={() => dismiss(t.id)}
                className="shrink-0 text-content-subtle hover:text-content"
              >
                <span aria-hidden className="text-lg leading-none">
                  ×
                </span>
              </button>
            </div>
          );
        })}
      </div>
    </ToastContext.Provider>
  );
}

export function useToast(): ToastContextValue {
  const ctx = useContext(ToastContext);
  if (!ctx) {
    throw new Error("useToast must be used within <ToastProvider>");
  }
  return ctx;
}
