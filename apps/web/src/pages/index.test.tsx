import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen } from "@testing-library/react";
import { RootPage } from "./index";
import * as hooks from "@/api/hooks";
import { createWrapper } from "@/test/utils";

vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useMe: vi.fn(),
  };
});

vi.mock("./dashboard", () => ({
  DashboardPage: () => <div data-testid="dashboard">Dashboard</div>,
}));

vi.mock("./home", () => ({
  HomePage: () => <div data-testid="home">Home</div>,
}));

describe("RootPage", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("shows a spinner while session is loading", () => {
    vi.mocked(hooks.useMe).mockReturnValue({
      data: undefined,
      isLoading: true,
    } as ReturnType<typeof hooks.useMe>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<RootPage />, { wrapper });

    expect(screen.getByRole("status")).toBeInTheDocument();
    expect(screen.queryByTestId("dashboard")).not.toBeInTheDocument();
    expect(screen.queryByTestId("home")).not.toBeInTheDocument();
  });

  it("renders the dashboard when the user is authenticated", () => {
    vi.mocked(hooks.useMe).mockReturnValue({
      data: { id: "u1", email: "user@example.com" },
      isLoading: false,
    } as ReturnType<typeof hooks.useMe>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<RootPage />, { wrapper });

    expect(screen.getByTestId("dashboard")).toBeInTheDocument();
    expect(screen.queryByTestId("home")).not.toBeInTheDocument();
  });

  it("renders the landing page when the user is not authenticated", () => {
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
    } as ReturnType<typeof hooks.useMe>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<RootPage />, { wrapper });

    expect(screen.getByTestId("home")).toBeInTheDocument();
    expect(screen.queryByTestId("dashboard")).not.toBeInTheDocument();
  });

  it("renders the landing page when the session query errored", () => {
    vi.mocked(hooks.useMe).mockReturnValue({
      data: undefined,
      isLoading: false,
      isError: true,
      error: new Error("network down"),
    } as ReturnType<typeof hooks.useMe>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<RootPage />, { wrapper });

    expect(screen.getByTestId("home")).toBeInTheDocument();
  });
});
