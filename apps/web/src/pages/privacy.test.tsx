import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { PrivacyPage } from "./privacy";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

describe("PrivacyPage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    expect(screen.getByRole("heading", { level: 1, name: "Privacy Policy" })).toBeInTheDocument();
  });

  it("renders the draft banner", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    expect(screen.getByText(/draft — needs lawyer review/i)).toBeInTheDocument();
  });

  it("mentions the four subprocessors by name", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    expect(screen.getByText("Authentik")).toBeInTheDocument();
    expect(screen.getByText("Postmark")).toBeInTheDocument();
    expect(screen.getByText("Cloudflare")).toBeInTheDocument();
    expect(screen.getAllByText(/payment processor/i).length).toBeGreaterThan(0);
  });

  it("states that only essential session cookies are used", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    expect(screen.getByText(/essential session cookies/i)).toBeInTheDocument();
  });

  it("links to the contact email", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    const emailLinks = screen.getAllByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLinks.length).toBeGreaterThan(0);
    emailLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
    });
  });

  it("links to Terms and Refund pages", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<PrivacyPage />, { wrapper });

    // Multiple "Terms of Service" links: in-body cross-link + footer nav "Terms".
    // The in-body link goes to /terms; verify at least one such link exists.
    const termsLinks = screen.getAllByRole("link", { name: /terms of service/i });
    expect(termsLinks.length).toBeGreaterThan(0);
    termsLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/terms");
    });

    const refundLinks = screen.getAllByRole("link", { name: /refund policy/i });
    expect(refundLinks.length).toBeGreaterThan(0);
    refundLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/refund");
    });
  });
});
