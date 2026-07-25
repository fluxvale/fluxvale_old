import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { RefundPage } from "./refund";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

describe("RefundPage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    expect(screen.getByRole("heading", { level: 1, name: "Refund Policy" })).toBeInTheDocument();
  });

  it("renders the draft banner", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    expect(screen.getByText(/draft — needs lawyer review/i)).toBeInTheDocument();
  });

  it("states the 14-day refund window for unused credits", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    // "14 days" appears in both the refund-window section and the non-refundable
    // items section. Verify it appears at least once.
    expect(screen.getAllByText(/14 days/i).length).toBeGreaterThan(0);
  });

  it("calls out consumed credits and welcome credits as non-refundable", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    expect(screen.getAllByText(/already been consumed/i).length).toBeGreaterThan(0);
    expect(screen.getAllByText(/welcome credits/i).length).toBeGreaterThan(0);
  });

  it("links to Terms of Service from the non-refundable items section", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    const termsLinks = screen.getAllByRole("link", { name: /terms of service/i });
    expect(termsLinks.length).toBeGreaterThan(0);
    termsLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", "/terms");
    });
  });

  it("links to the contact email for refund requests", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    const emailLinks = screen.getAllByRole("link", {
      name: BUSINESS_IDENTITY.contactEmail,
    });
    expect(emailLinks.length).toBeGreaterThan(0);
    emailLinks.forEach((link) => {
      expect(link).toHaveAttribute("href", `mailto:${BUSINESS_IDENTITY.contactEmail}`);
    });
  });

  it("uses provider-neutral language for payment processing", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<RefundPage />, { wrapper });

    expect(screen.queryByText(/Dodo Payments/)).not.toBeInTheDocument();
    expect(screen.getByText(/payment processor/i)).toBeInTheDocument();
  });
});
