import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { PublicLayout } from "./PublicLayout";
import { BUSINESS_IDENTITY } from "./business-identity";

describe("PublicLayout", () => {
  it("renders the FluxVale logo in header and footer", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    // Two logos = two sr-only "FluxVale" labels (the visible wordmark is aria-hidden).
    expect(screen.getAllByText("FluxVale")).toHaveLength(2);
  });

  it("renders a Sign in link pointing to /login", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    const signInLinks = screen.getAllByRole("link", { name: /sign in/i });
    expect(signInLinks.length).toBeGreaterThan(0);
    signInLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/login");
    });
  });

  it("renders footer links to /privacy, /terms, /refund", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    expect(screen.getByRole("link", { name: "Privacy" })).toHaveAttribute("href", "/privacy");
    expect(screen.getByRole("link", { name: "Terms" })).toHaveAttribute("href", "/terms");
    expect(screen.getByRole("link", { name: "Refund" })).toHaveAttribute("href", "/refund");
  });

  it("renders the contact email as a mailto link", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    const emailLink = screen.getByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLink).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
  });

  it("renders the GitHub link to the public repo", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    const githubLink = screen.getByRole("link", { name: "GitHub" });
    expect(githubLink).toHaveAttribute("href", BUSINESS_IDENTITY.githubUrl);
  });

  it("renders the footer copyright with the business operator name and country", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PublicLayout>page content</PublicLayout>, { wrapper });

    // The footer shows: "© {year} FluxVale · Operated by {operatorName}, {country}"
    const year = new Date().getFullYear();
    expect(
      screen.getByText(
        (_, node) =>
          !!node &&
          node.textContent ===
            `© ${year} ${BUSINESS_IDENTITY.legalName} · Operated by ${BUSINESS_IDENTITY.operatorName}, ${BUSINESS_IDENTITY.country}`
      )
    ).toBeInTheDocument();
  });

  it("renders children inside the main content area", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(
      <PublicLayout>
        <div data-testid="page-content">page content</div>
      </PublicLayout>,
      { wrapper }
    );

    expect(screen.getByTestId("page-content")).toBeInTheDocument();
  });
});
