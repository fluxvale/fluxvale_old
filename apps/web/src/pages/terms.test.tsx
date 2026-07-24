import { describe, it, expect } from "vitest";
import { render, screen, within } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { TermsPage } from "./terms";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

describe("TermsPage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    expect(screen.getByRole("heading", { level: 1, name: "Terms of Service" })).toBeInTheDocument();
  });

  it("renders the draft banner", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    expect(screen.getByText(/draft — needs lawyer review/i)).toBeInTheDocument();
  });

  it("uses provider-neutral language for billing (no MoR name)", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    expect(screen.queryByText(/Dodo Payments/)).not.toBeInTheDocument();
    expect(screen.getAllByText(/payment processor/i).length).toBeGreaterThan(0);
  });

  it("links to the Acceptable Use Policy", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const aupLinks = screen.getAllByRole("link", { name: /Acceptable Use Policy/i });
    expect(aupLinks.length).toBeGreaterThan(0);
    expect(aupLinks[0]).toHaveAttribute("href", "/acceptable-use");
  });

  it("links to the DMCA Policy", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const dmcaLink = screen.getByRole("link", { name: /DMCA Policy/i });
    expect(dmcaLink).toHaveAttribute("href", "/dmca");
  });

  it("links to the Refund Policy from the billing section", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const refundLinks = screen.getAllByRole("link", { name: /refund policy/i });
    expect(refundLinks.length).toBeGreaterThan(0);
    refundLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/refund");
    });
  });

  it("links to the Privacy Policy from the termination section", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const privacyLinks = screen.getAllByRole("link", { name: /privacy policy/i });
    expect(privacyLinks.length).toBeGreaterThan(0);
    privacyLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/privacy");
    });
  });

  it("links to the contact email", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const emailLinks = screen.getAllByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLinks.length).toBeGreaterThan(0);
    emailLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
    });
  });

  it("mentions the governing-law country in the Governing law section", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<TermsPage />, { wrapper });

    const governingHeading = screen.getByRole("heading", { name: /governing law/i });
    // The country should appear at least once in the section that follows the heading.
    // Use the heading's parent <section> as the scope.
    const section = governingHeading.closest("section") ?? document.body;
    expect(
      within(section).getAllByText(new RegExp(BUSINESS_IDENTITY.country, "i")).length
    ).toBeGreaterThan(0);
  });
});
