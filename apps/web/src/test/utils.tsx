import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { MemoryRouter, type MemoryRouterProps } from "react-router-dom";
import type { ReactNode, ReactElement } from "react";

interface CreateWrapperOptions {
  /** QueryClient configuration options */
  queryClient?: QueryClient;
  /** MemoryRouter configuration (if not provided, no router wrapper) */
  router?: MemoryRouterProps;
  /** Whether to wrap with router */
  withRouter?: boolean;
}

interface WrapperResult {
  /** The wrapper component to pass to render/renderHook */
  wrapper: React.FC<{ children: ReactNode }>;
  /** The QueryClient instance for cache manipulation in tests */
  queryClient: QueryClient;
}

/**
 * Creates a test wrapper with QueryClient and optional MemoryRouter.
 *
 * @example
 * // For hooks (QueryClient only)
 * const { wrapper } = createWrapper();
 * const { result } = renderHook(() => useMe(), { wrapper });
 *
 * @example
 * // For components with routing
 * const { wrapper } = createWrapper({
 *   router: { initialEntries: ["/login"] }
 * });
 * render(<LoginPage />, { wrapper });
 *
 * @example
 * // With custom QueryClient
 * const queryClient = new QueryClient({...});
 * const { wrapper } = createWrapper({ queryClient });
 */
export function createWrapper(options: CreateWrapperOptions = {}): WrapperResult {
  const queryClient = options.queryClient ?? createTestQueryClient();
  const withRouter = options.withRouter ?? options.router !== undefined;

  const Wrapper: React.FC<{ children: ReactNode }> = ({ children }) => {
    let element: ReactElement = (
      <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>
    );

    if (withRouter) {
      element = <MemoryRouter {...options.router}>{element}</MemoryRouter>;
    }

    return element;
  };

  return { wrapper: Wrapper, queryClient };
}

/**
 * Creates a QueryClient with test-friendly defaults (no retries).
 */
export function createTestQueryClient(): QueryClient {
  return new QueryClient({
    defaultOptions: {
      queries: {
        retry: false,
      },
    },
  });
}
