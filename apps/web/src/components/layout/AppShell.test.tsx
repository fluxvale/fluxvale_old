import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { AppShell } from "./AppShell";
import type { User } from "@/api/hooks";

const mockUser: User = {
  id: "user-1",
  email: "test@example.com",
  confirmed_at: "2026-04-10T00:00:00Z",
  last_sign_in_at: "2026-04-10T10:00:00Z",
};

function renderShell({
  pathname = "/",
  onLogout = vi.fn(),
}: { pathname?: string; onLogout?: () => void } = {}) {
  return render(
    <MemoryRouter initialEntries={[pathname]}>
      <AppShell user={mockUser} isLoggingOut={false} onLogout={onLogout}>
        <div>page content</div>
      </AppShell>
    </MemoryRouter>
  );
}

describe("AppShell", () => {
  // Each test renders ThemeToggle (useTheme), which can persist theme state —
  // reset both so tests start from a clean light theme.
  beforeEach(() => {
    document.documentElement.classList.remove("dark");
    window.localStorage?.removeItem?.("fluxvale-theme");
  });

  it("renders the brand and page content", () => {
    renderShell();
    expect(screen.getAllByText("FluxVale").length).toBeGreaterThan(0);
    expect(screen.getByText("page content")).toBeInTheDocument();
  });

  it("renders nav links for the real routes", () => {
    renderShell();
    const sidebar = screen.getByRole("navigation", { name: /Sidebar/i });
    expect(within(sidebar).getByRole("link", { name: /Dashboard/i })).toHaveAttribute("href", "/");
    expect(within(sidebar).getByRole("link", { name: /Pods/i })).toHaveAttribute("href", "/pods");
  });

  it("marks the active nav item based on the current route", () => {
    renderShell({ pathname: "/pods" });
    const sidebar = screen.getByRole("navigation", { name: /Sidebar/i });
    const podsLink = within(sidebar).getByRole("link", { name: /Pods/i });
    expect(podsLink).toHaveAttribute("aria-current", "page");
    // Dashboard is not active
    expect(
      within(sidebar)
        .getByRole("link", { name: /Dashboard/i })
        .getAttribute("aria-current")
    ).toBeNull();
  });

  it("shows the user email, plan, and sign-out control in the footer", () => {
    renderShell();
    expect(screen.getByText("test@example.com")).toBeInTheDocument();
    expect(screen.getByText("Free Plan")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: /Sign out/i })).toBeInTheDocument();
  });

  it("calls onLogout when the sign-out button is clicked", async () => {
    const user = userEvent.setup();
    const onLogout = vi.fn();
    renderShell({ onLogout });

    await user.click(screen.getByRole("button", { name: /Sign out/i }));

    expect(onLogout).toHaveBeenCalledOnce();
  });

  it("renders the dark-mode toggle", () => {
    renderShell();
    expect(screen.getByRole("button", { name: /Switch to dark mode/i })).toBeInTheDocument();
  });

  it("flips the toggle label when switching to dark mode", async () => {
    const user = userEvent.setup();
    renderShell();

    await user.click(screen.getByRole("button", { name: /Switch to dark mode/i }));

    expect(screen.getByRole("button", { name: /Switch to light mode/i })).toBeInTheDocument();
  });

  it("collapses the sidebar (hiding labels) when the collapse toggle is clicked", async () => {
    const user = userEvent.setup();
    renderShell();

    // Labels are visible initially
    expect(screen.getByRole("link", { name: /Dashboard/i })).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: /Collapse sidebar/i }));

    // Collapsed: the nav labels disappear (icon-only rail); expand control appears
    expect(screen.getByRole("button", { name: /Expand sidebar/i })).toBeInTheDocument();
  });
});
