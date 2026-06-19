import type { ReactElement } from "react";
import { WifiOff } from "lucide-react";
import { useOnlineStatus } from "@/hooks/useOnlineStatus";

/**
 * Offline notification banner that appears at the bottom right
 * when the browser detects it's offline.
 * Auto-hides when connection is restored.
 */
export function OfflineNotification(): ReactElement | null {
  const isOnline = useOnlineStatus();

  if (isOnline) {
    return null;
  }

  return (
    <div className="fixed bottom-4 right-4 z-50 transition-all duration-300 ease-out">
      <div className="bg-warning-muted border border-border-warning text-content px-4 py-3 rounded-lg shadow-lg flex items-center gap-3 max-w-sm translate-y-0 opacity-100">
        <WifiOff className="w-5 h-5 text-warning flex-shrink-0" aria-hidden="true" />
        <div className="flex-1">
          <p className="font-medium text-sm">Connection lost</p>
          <p className="text-xs text-content-muted mt-0.5">
            Changes may not be saved until connection is restored.
          </p>
        </div>
      </div>
    </div>
  );
}
