import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { LegalPage } from "./LegalPage";

describe("LegalPage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(
      <LegalPage title="Test Legal Document" lastUpdated="2026-07-21">
        body content
      </LegalPage>,
      { wrapper }
    );

    expect(
      screen.getByRole("heading", { level: 1, name: "Test Legal Document" })
    ).toBeInTheDocument();
  });

  it("renders the last-updated stamp as a human-readable date", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(
      <LegalPage title="Test" lastUpdated="2026-07-21">
        body content
      </LegalPage>,
      { wrapper }
    );

    expect(screen.getByText("Last updated: July 21, 2026")).toBeInTheDocument();
  });

  it("renders children inside the content area", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(
      <LegalPage title="Test" lastUpdated="2026-07-21">
        <p data-testid="legal-body">A paragraph of legal text.</p>
      </LegalPage>,
      { wrapper }
    );

    expect(screen.getByTestId("legal-body")).toBeInTheDocument();
  });

  it("wraps content in PublicLayout (renders footer legal nav)", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(
      <LegalPage title="Test" lastUpdated="2026-07-21">
        body content
      </LegalPage>,
      { wrapper }
    );

    // PublicLayout renders the footer with links to the three legal pages.
    expect(screen.getByRole("link", { name: "Privacy" })).toHaveAttribute("href", "/privacy");
    expect(screen.getByRole("link", { name: "Terms" })).toHaveAttribute("href", "/terms");
    expect(screen.getByRole("link", { name: "Refund" })).toHaveAttribute("href", "/refund");
  });
});
