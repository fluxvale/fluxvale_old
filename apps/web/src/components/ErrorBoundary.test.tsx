import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { ErrorBoundary } from "./ErrorBoundary";

const consoleErrorSpy = vi.spyOn(console, "error").mockImplementation(() => {});

function renderBoundary(children: React.ReactNode) {
  return render(<MemoryRouter>{children}</MemoryRouter>);
}

const ThrowOnRender: React.FC<{ message?: string }> = ({ message = "boom" }) => {
  throw new Error(message);
};

describe("ErrorBoundary", () => {
  beforeEach(() => {
    consoleErrorSpy.mockClear();
  });

  it("renders children when no error is thrown", () => {
    renderBoundary(
      <ErrorBoundary>
        <div data-testid="child">child content</div>
      </ErrorBoundary>
    );
    expect(screen.getByTestId("child")).toBeInTheDocument();
  });

  it("renders the fallback UI when a child throws", () => {
    renderBoundary(
      <ErrorBoundary>
        <ThrowOnRender />
      </ErrorBoundary>
    );
    expect(screen.getByRole("heading", { name: "Something went wrong" })).toBeInTheDocument();
    expect(screen.getByText(/An unexpected error occurred/)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Reload Page" })).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "Go Home" })).toHaveAttribute("href", "/");
  });
});
