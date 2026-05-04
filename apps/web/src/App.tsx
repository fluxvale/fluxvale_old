import { QueryClientProvider } from "@tanstack/react-query";
import { ReactQueryDevtools } from "@tanstack/react-query-devtools";
import { BrowserRouter, Routes, Route } from "react-router-dom";
import type { ReactNode } from "react";
import { queryClient } from "./lib/query-client";
import { ErrorBoundary } from "./components/ErrorBoundary";
import { OfflineNotification } from "./components/OfflineNotification";

// Pages
import { LoginPage } from "./pages/login";
import { VerifyPage } from "./pages/auth/verify";
import { DashboardPage } from "./pages/dashboard";
import { NotFoundPage } from "./pages/404";
import { PodListPage } from "./pages/pods";
import { NewPodPage } from "./pages/pods/new";
import { PodDetailPage } from "./pages/pods/[id]";

/**
 * Wraps a route element with its own error boundary.
 * Prevents a crash in one route from taking down the entire app.
 */
function RouteErrorBoundary({ children }: { children: ReactNode }) {
  return <ErrorBoundary>{children}</ErrorBoundary>;
}

function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <BrowserRouter>
        <Routes>
          {/* Public routes - each with its own error boundary */}
          <Route
            path="/login"
            element={
              <RouteErrorBoundary>
                <LoginPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/auth/verify"
            element={
              <RouteErrorBoundary>
                <VerifyPage />
              </RouteErrorBoundary>
            }
          />

          {/* Protected routes */}
          <Route
            path="/"
            element={
              <RouteErrorBoundary>
                <DashboardPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/pods"
            element={
              <RouteErrorBoundary>
                <PodListPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/pods/new"
            element={
              <RouteErrorBoundary>
                <NewPodPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/pods/:id"
            element={
              <RouteErrorBoundary>
                <PodDetailPage />
              </RouteErrorBoundary>
            }
          />

          {/* 404 */}
          <Route
            path="*"
            element={
              <RouteErrorBoundary>
                <NotFoundPage />
              </RouteErrorBoundary>
            }
          />
        </Routes>
        <OfflineNotification />
      </BrowserRouter>
      <ReactQueryDevtools initialIsOpen={false} />
    </QueryClientProvider>
  );
}

export default App;
