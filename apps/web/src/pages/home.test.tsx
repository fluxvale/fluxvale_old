import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { HomePage } from "./home";
import { createWrapper } from "@/test/utils";

describe("HomePage", () => {
  it("renders the FluxVale brand in header and footer", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getAllByText("FluxVale")).toHaveLength(2);
  });

  it("renders the hero headline", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText("Ship your apps.")).toBeInTheDocument();
    expect(screen.getByText("Skip the infrastructure.")).toBeInTheDocument();
  });

  it("renders feature cards", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText("Deploy in seconds")).toBeInTheDocument();
    expect(screen.getByText("Container-native")).toBeInTheDocument();
    expect(screen.getByText("Always on")).toBeInTheDocument();
  });

  it("renders sign-in links pointing to /login", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    const signInLinks = screen.getAllByRole("link", { name: /sign in/i });
    expect(signInLinks.length).toBeGreaterThan(0);
    signInLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/login");
    });
  });

  it("renders a 'Learn more' link to the GitHub repo", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    const link = screen.getByRole("link", { name: /learn more/i });
    expect(link).toHaveAttribute("href", "https://github.com/FluxVale/fluxvale");
  });
});
