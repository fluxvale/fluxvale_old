import { QueryClient } from "@tanstack/react-query";

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,
      retry: 1,
      refetchOnWindowFocus: false,
    },
  },
});

// Attach to window for DevTools
(window as unknown as { __TANSTACK_QUERY_CLIENT__: QueryClient }).__TANSTACK_QUERY_CLIENT__ =
  queryClient;
