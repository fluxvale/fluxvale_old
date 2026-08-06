import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { MemoryRouter, Routes, Route, type MemoryRouterProps } from "react-router-dom";
import type { ReactNode, ReactElement } from "react";
import type { UseQueryResult, UseMutationResult } from "@tanstack/react-query";
import type { User } from "@/api/client";

interface RouteConfig {
  path: string;
  element: ReactElement;
}

interface CreateWrapperOptions {
  /** QueryClient configuration options */
  queryClient?: QueryClient;
  /** MemoryRouter configuration (if not provided, no router wrapper) */
  router?: MemoryRouterProps;
  /** Whether to wrap with router */
  withRouter?: boolean;
  /** Route configurations - when provided, children will be rendered at the first route's path */
  routes?: RouteConfig[];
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
 * // With routes for navigation testing
 * const { wrapper } = createWrapper({
 *   router: { initialEntries: ["/login"] },
 *   routes: [
 *     { path: "/login", element: <div>Login</div> },
 *     { path: "/", element: <div>Dashboard</div> }
 *   ]
 * });
 *
 * @example
 * // With custom QueryClient
 * const queryClient = new QueryClient({...});
 * const { wrapper } = createWrapper({ queryClient });
 */
export function createWrapper(options: CreateWrapperOptions = {}): WrapperResult {
  const queryClient = options.queryClient ?? createTestQueryClient();
  const withRouter =
    options.withRouter ?? (options.router !== undefined || options.routes !== undefined);

  const Wrapper: React.FC<{ children: ReactNode }> = ({ children }) => {
    const element: ReactElement = (
      <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>
    );

    if (withRouter) {
      const routes = options.routes;
      return (
        <MemoryRouter {...options.router}>
          {routes ? (
            <Routes>
              {routes.map((route) => (
                <Route key={route.path} path={route.path} element={route.element} />
              ))}
              {/*
                Catch-all route only added when no explicit routes provided.
                When routes are provided, the component under test should be
                rendered via one of those routes, not through the catch-all.
              */}
              {!routes && <Route path="*" element={element} />}
            </Routes>
          ) : (
            element
          )}
        </MemoryRouter>
      );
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

// =============================================================================
// Mock Factory Functions
// =============================================================================
// These factories provide sensible defaults for TanStack Query hook mocks,
// reducing boilerplate in test files and making tests more maintainable.
// Uses type assertions because TanStack Query's discriminated union types
// are too strict for simple mock objects.
//
// The `overrides` parameters use a flat mapped type over the result union
// (rather than `Partial<Union>`, which distributes into a union of partials
// and re-imposes the literal discriminants). This lets callers freely set any
// status flag (e.g. `isSuccess: true`) without the union rejecting a `boolean`
// where one branch wants `false`.
// =============================================================================

/**
 * Flat optional view of a query result: every field optional, typed as the
 * union-wide value (so discriminants widen to `boolean`, not literal unions).
 */
type QueryResultOverrides<T> = {
  [K in keyof UseQueryResult<T, Error>]?: UseQueryResult<T, Error>[K];
};

/**
 * Flat optional view of a mutation result (see QueryResultOverrides).
 */
type MutationResultOverrides<TData, TError, TVariables> = {
  [K in keyof UseMutationResult<TData, TError, TVariables, unknown>]?: UseMutationResult<
    TData,
    TError,
    TVariables,
    unknown
  >[K];
};

/**
 * Creates a mock UseQueryResult with sensible defaults.
 * Override specific fields as needed for your test case.
 */
export function createMockQuery<T>(
  overrides: QueryResultOverrides<T> = {}
): UseQueryResult<T, Error> {
  const defaultQuery = {
    data: undefined as T,
    dataUpdatedAt: Date.now(),
    error: null,
    errorUpdateCount: 0,
    errorUpdatedAt: 0,
    failureCount: 0,
    failureReason: null,
    fetchStatus: "idle",
    isError: false,
    isFetched: true,
    isFetchedAfterMount: true,
    isFetching: false,
    isLoading: false,
    isLoadingError: false,
    isInitialLoading: false,
    isPending: false,
    isPaused: false,
    isPlaceholderData: false,
    isRefetchError: false,
    isRefetching: false,
    isStale: false,
    isSuccess: true,
    refetch: vi.fn(),
    status: "success",
  };

  return { ...defaultQuery, ...overrides } as UseQueryResult<T, Error>;
}

/**
 * Creates a mock UseMutationResult with sensible defaults.
 * Override specific fields as needed for your test case.
 */
export function createMockMutation<TData = unknown, TError = Error, TVariables = string>(
  overrides: MutationResultOverrides<TData, TError, TVariables> = {}
): UseMutationResult<TData, TError, TVariables, unknown> {
  const defaultMutation = {
    data: undefined,
    dataUpdatedAt: 0,
    error: null,
    errorUpdateCount: 0,
    errorUpdatedAt: 0,
    failureCount: 0,
    failureReason: null,
    isError: false,
    isIdle: true,
    isPaused: false,
    isPending: false,
    isSuccess: false,
    mutate: vi.fn(),
    mutateAsync: vi.fn(),
    reset: vi.fn(),
    status: "idle",
    submittedAt: 0,
    variables: undefined,
  };

  return { ...defaultMutation, ...overrides } as UseMutationResult<
    TData,
    TError,
    TVariables,
    unknown
  >;
}

/**
 * Pre-built mock for useMe hook (returns User | null).
 */
export function createMockMe(
  overrides: Partial<UseQueryResult<User | null, Error>> = {}
): UseQueryResult<User | null, Error> {
  return createMockQuery<User | null>({
    data: null,
    isSuccess: true,
    status: "success",
    ...overrides,
  });
}

/**
 * Pre-built mock for useLogout hook (returns `{ end_session_url?: string }`,
 * matching the real mutation's TData).
 */
export function createMockLogout(
  overrides: MutationResultOverrides<{ end_session_url?: string }, Error, void> = {}
): UseMutationResult<{ end_session_url?: string }, Error, void, unknown> {
  return createMockMutation<{ end_session_url?: string }, Error, void>({
    isIdle: true,
    isPending: false,
    isSuccess: false,
    status: "idle",
    ...overrides,
  });
}
