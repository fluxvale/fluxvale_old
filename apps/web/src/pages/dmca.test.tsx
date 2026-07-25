import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { createWrapper } from "@/test/utils";
import { DmcaPage } from "./dmca";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

describe("DmcaPage", () => {
  it("renders the page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(screen.getByRole("heading", { level: 1, name: "DMCA Policy" })).toBeInTheDocument();
  });

  it("renders the draft banner", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(screen.getByText(/draft — needs lawyer review/i)).toBeInTheDocument();
  });

  it("shows the copyright agent email", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(screen.getAllByText(BUSINESS_IDENTITY.copyrightEmail).length).toBeGreaterThan(0);
  });

  it("describes the takedown notice requirements", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(screen.getAllByText(/electronic signature/i).length).toBeGreaterThan(0);
    expect(screen.getAllByText(/good-faith belief/i).length).toBeGreaterThan(0);
    expect(screen.getAllByText(/penalty of perjury/i).length).toBeGreaterThan(0);
  });

  it("describes the counter-notice procedure", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(screen.getByRole("heading", { level: 2, name: /counter-notice/i })).toBeInTheDocument();
  });

  it("mentions repeat infringer termination", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<DmcaPage />, { wrapper });

    expect(
      screen.getByRole("heading", { level: 2, name: /repeat infringer/i })
    ).toBeInTheDocument();
  });
});
