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

  it("renders the repositioned hero headline (catalog-PaaS, not dev-PaaS)", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText("Self-host your favorite apps.")).toBeInTheDocument();
    expect(screen.getByText("Without running a server.")).toBeInTheDocument();
  });

  it("renders hero subhead mentioning open-source apps and managed infrastructure", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText(/open-source apps you love/i)).toBeInTheDocument();
    expect(screen.getByText(/managed infrastructure/i)).toBeInTheDocument();
  });

  it("renders the three catalog-PaaS feature cards", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText("1-click installs")).toBeInTheDocument();
    expect(screen.getByText("Zero ops")).toBeInTheDocument();
    expect(screen.getByText("Transparent pricing")).toBeInTheDocument();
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

  it("renders the three pay-as-you-go rates with corrected RepoCloud-parity values", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText("CPU")).toBeInTheDocument();
    expect(screen.getByText("RAM")).toBeInTheDocument();
    expect(screen.getByText("Storage")).toBeInTheDocument();

    // CPU and RAM share the same $0.001/hr rate; Storage is $0.0001/hr.
    expect(screen.getAllByText("$0.001")).toHaveLength(2);
    expect(screen.getByText("$0.0001")).toBeInTheDocument();
  });

  it("renders per-month equivalents (24/7 operation) for each resource", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText(/\$0\.73 \/ core/)).toBeInTheDocument();
    expect(screen.getByText(/\$0\.73 \/ GB/)).toBeInTheDocument();
    expect(screen.getByText(/\$0\.07 \/ GB/)).toBeInTheDocument();
  });

  it("renders the welcome bonus callout", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText(/\$3 in free credits when you sign up/i)).toBeInTheDocument();
    expect(screen.getByText(/no credit card required/i)).toBeInTheDocument();
  });

  it("renders the worked monthly example for a typical app", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByText(/\$2\.92\/month/i)).toBeInTheDocument();
  });

  it("does NOT claim 'stop and pay only for storage' (feature pending fluxvale-06h)", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.queryByText(/stop.*pay only for storage/i)).not.toBeInTheDocument();
    expect(screen.queryByText(/stop.*storage only/i)).not.toBeInTheDocument();
  });

  it("renders the final CTA section with 'Ready to self-host?' headline", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

    expect(screen.getByRole("heading", { name: /ready to self-host\?/i })).toBeInTheDocument();
  });

  it("renders a 'Get started' link in the final CTA pointing to /login", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<HomePage />, { wrapper });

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

    const emailLinks = screen.getAllByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLinks.length).toBeGreaterThan(0);
    emailLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
    });
  });
});
