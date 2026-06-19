import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { DashboardHeader } from "./DashboardHeader";

function renderHeader(props: Partial<React.ComponentProps<typeof DashboardHeader>> = {}) {
  return render(
    <MemoryRouter>
      <DashboardHeader user={null} isLoggingOut={false} onLogout={vi.fn()} {...props} />
    </MemoryRouter>
  );
}

describe("DashboardHeader", () => {
  it("renders the fallback avatar when user is null", () => {
    renderHeader({ user: null });
    expect(screen.getByText("?")).toBeInTheDocument();
  });

  it("renders the user email and avatar initial when user is provided", () => {
    renderHeader({
      user: {
        id: "u1",
        email: "alice@fluxvale.com",
        inserted_at: "",
        updated_at: "",
      },
    });
    expect(screen.getAllByText("alice@fluxvale.com").length).toBeGreaterThan(0);
    expect(screen.getByText("AL")).toBeInTheDocument();
  });
});
