import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { HomePage } from "./home";
import { createWrapper } from "@/test/utils";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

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
    expect(link).toHaveAttribute("href", BUSINESS_IDENTITY.githubUrl);
  });

  it("renders the pricing section header and credit-model subhead", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(
      screen.getByRole("heading", { name: /simple, pay-as-you-go pricing/i })
    ).toBeInTheDocument();
    expect(screen.getByText(/one credit equals one us cent/i)).toBeInTheDocument();
  });

  it("renders the three pay-as-you-go rates (CPU, RAM, Storage)", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    // Rate names appear as card titles; rates themselves as formatted strings.
    expect(screen.getByText("CPU")).toBeInTheDocument();
    expect(screen.getByText("$0.60")).toBeInTheDocument();

    expect(screen.getByText("RAM")).toBeInTheDocument();
    expect(screen.getByText("$0.03")).toBeInTheDocument();

    expect(screen.getByText("Storage")).toBeInTheDocument();
    expect(screen.getByText("$0.01")).toBeInTheDocument();
  });

  it("renders the welcome bonus callout", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText(/\$3 in free credits when you sign up/i)).toBeInTheDocument();
    expect(screen.getByText(/no credit card required/i)).toBeInTheDocument();
  });

  it("renders the worked example with the $0.64/hour figure", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getAllByText(/\$0\.64\/hour/i).length).toBeGreaterThan(0);
  });

  it("renders the final CTA section with 'Ready to ship?' headline", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByRole("heading", { name: /ready to ship\?/i })).toBeInTheDocument();
  });

  it("renders a 'Get started' link in the final CTA pointing to /login", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    // Multiple "Get started" links: hero CTA + final CTA. All should point to /login.
    const getStartedLinks = screen.getAllByRole("link", { name: /get started/i });
    expect(getStartedLinks.length).toBeGreaterThan(0);
    getStartedLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/login");
    });
  });

  it("renders an 'Email us' button with a mailto link", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    const emailUsButton = screen.getByRole("link", { name: /email us/i });
    expect(emailUsButton).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
  });

  it("renders the contact email as a mailto link in the CTA text", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    // The contact email appears in: footer (PR 1), CTA text body, and the Email us button.
    // At least one of those should be a mailto link.
    const emailLinks = screen.getAllByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLinks.length).toBeGreaterThan(0);
    emailLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
    });
  });
});
