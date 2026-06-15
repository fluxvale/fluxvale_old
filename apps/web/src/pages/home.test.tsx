import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { HomePage } from "./home";
import { createWrapper } from "@/test/utils";

describe("HomePage", () => {
  it("renders the FluxVale brand in the header", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getAllByText("FluxVale").length).toBeGreaterThan(0);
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
});
