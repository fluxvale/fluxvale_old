import { QueryClientProvider } from "@tanstack/react-query";
import { BrowserRouter, Routes, Route } from "react-router-dom";
import type { ReactNode } from "react";
import { queryClient } from "./lib/query-client";
import { ErrorBoundary } from "./components/ErrorBoundary";
import { OfflineNotification } from "./components/OfflineNotification";

// Lazy import ReactQueryDevtools only in development
const ReactQueryDevtools = import.meta.env.DEV
  ? (await import("@tanstack/react-query-devtools")).ReactQueryDevtools
  : null;

// Pages
import { LoginPage } from "./pages/login";
import { RootPage } from "./pages";
import { NotFoundPage } from "./pages/404";
import { PodListPage } from "./pages/pods";
import { NewPodPage } from "./pages/pods/new";
import { PodDetailPage } from "./pages/pods/[id]";
import { CatalogPage } from "./pages/catalog";
import { PrivacyPage } from "./pages/privacy";
import { TermsPage } from "./pages/terms";
import { RefundPage } from "./pages/refund";
import { DmcaPage } from "./pages/dmca";
import { AcceptableUsePage } from "./pages/acceptable_use";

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
          {/* Root route - renders dashboard for authenticated users,
              marketing landing page for everyone else (GitHub-style). */}
          <Route
            path="/"
            element={
              <RouteErrorBoundary>
                <RootPage />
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
          <Route
            path="/catalog"
            element={
              <RouteErrorBoundary>
                <CatalogPage />
              </RouteErrorBoundary>
            }
          />
          {/* Public legal pages */}
          <Route
            path="/privacy"
            element={
              <RouteErrorBoundary>
                <PrivacyPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/terms"
            element={
              <RouteErrorBoundary>
                <TermsPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/refund"
            element={
              <RouteErrorBoundary>
                <RefundPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/dmca"
            element={
              <RouteErrorBoundary>
                <DmcaPage />
              </RouteErrorBoundary>
            }
          />
          <Route
            path="/acceptable-use"
            element={
              <RouteErrorBoundary>
                <AcceptableUsePage />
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
      {ReactQueryDevtools && <ReactQueryDevtools initialIsOpen={false} />}
    </QueryClientProvider>
  );
}

export default App;
