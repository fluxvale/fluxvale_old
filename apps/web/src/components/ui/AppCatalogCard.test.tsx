import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { AppCatalogCard, type AppCatalogItem } from "./AppCatalogCard";

describe("AppCatalogCard", () => {
  const app: AppCatalogItem = {
    id: "vaultwarden",
    name: "Vaultwarden",
    category: "Security",
    description: "Bitwarden-compatible server.",
    stars: 27800,
    license: "AGPL-3.0",
    version: "1.32.0",
  };

  it("renders the app metadata and formats stars as k", () => {
    render(<AppCatalogCard app={app} />);
    expect(screen.getByText("Vaultwarden")).toBeInTheDocument();
    expect(screen.getByText("v1.32.0")).toBeInTheDocument();
    expect(screen.getByText("AGPL-3.0")).toBeInTheDocument();
    expect(screen.getByText("27.8k")).toBeInTheDocument();
  });

  it("shows an Install CTA and fires onInstall when not installed", async () => {
    const user = userEvent.setup();
    const onInstall = vi.fn();
    render(<AppCatalogCard app={app} onInstall={onInstall} />);
    await user.click(screen.getByRole("button", { name: "Install" }));
    expect(onInstall).toHaveBeenCalledWith("vaultwarden");
  });

  it("shows an Open CTA and fires onOpen when installed", async () => {
    const user = userEvent.setup();
    const onOpen = vi.fn();
    render(<AppCatalogCard app={{ ...app, installed: true }} onOpen={onOpen} />);
    await user.click(screen.getByRole("button", { name: "Open" }));
    expect(onOpen).toHaveBeenCalledWith("vaultwarden");
  });

  it("uses a custom renderIcon", () => {
    render(<AppCatalogCard app={app} renderIcon={() => <span data-testid="ic">VW</span>} />);
    expect(screen.getByTestId("ic")).toBeInTheDocument();
  });
});
