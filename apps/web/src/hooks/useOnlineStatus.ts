import { useState, useEffect } from "react";

/**
 * Hook to track browser online/offline status.
 * Uses navigator.onLine and window online/offline events.
 */
// SSR-safe initial state - defaults to online if navigator is unavailable
const getInitialOnlineStatus = (): boolean => {
  return typeof navigator !== "undefined" ? navigator.onLine : true;
};

export function useOnlineStatus(): boolean {
  const [isOnline, setIsOnline] = useState<boolean>(getInitialOnlineStatus);

  useEffect(() => {
    const handleOnline = () => setIsOnline(true);
    const handleOffline = () => setIsOnline(false);

    window.addEventListener("online", handleOnline);
    window.addEventListener("offline", handleOffline);

    return () => {
      window.removeEventListener("online", handleOnline);
      window.removeEventListener("offline", handleOffline);
    };
  }, []);

  return isOnline;
}
