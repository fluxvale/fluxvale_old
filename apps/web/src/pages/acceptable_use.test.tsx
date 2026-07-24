import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { AcceptableUsePage } from "./acceptable_use";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

describe("AcceptableUsePage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    expect(
      screen.getByRole("heading", { level: 1, name: "Acceptable Use Policy" })
    ).toBeInTheDocument();
  });

  it("renders the draft banner", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    expect(screen.getByText(/draft — needs lawyer review/i)).toBeInTheDocument();
  });

  it("lists prohibited content categories", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    expect(screen.getByRole("link", { name: /DMCA Policy/i })).toBeInTheDocument();
    expect(screen.getAllByText(/malware/i).length).toBeGreaterThan(0);
    expect(screen.getByText(/zero tolerance/i)).toBeInTheDocument();
  });

  it("mentions the abuse reporting email", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    expect(screen.getByText(BUSINESS_IDENTITY.abuseEmail)).toBeInTheDocument();
  });

  it("describes enforcement escalation", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    expect(screen.getByText(/written warning/i)).toBeInTheDocument();
    expect(screen.getByText(/permanent account termination/i)).toBeInTheDocument();
  });

  it("links to the DMCA Policy for copyright issues", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    const dmcaLink = screen.getByRole("link", { name: /DMCA Policy/i });
    expect(dmcaLink).toHaveAttribute("href", "/dmca");
  });

  it("links to the Terms of Service", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<AcceptableUsePage />, { wrapper });

    const termsLink = screen.getByRole("link", { name: /Terms of Service/i });
    expect(termsLink).toHaveAttribute("href", "/terms");
  });
});
