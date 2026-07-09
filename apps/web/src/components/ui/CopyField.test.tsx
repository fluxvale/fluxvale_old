import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { CopyField } from "./CopyField";

// Same clipboard-stub trick as CodeBlock: proxy the real navigator so
// userEvent.setup() keeps its userAgent etc., but clipboard.writeText is a spy.
const writeText = vi.fn().mockResolvedValue(undefined);

describe("CopyField", () => {
  beforeEach(() => {
    writeText.mockClear();
    const real = navigator;
    vi.stubGlobal(
      "navigator",
      new Proxy(real, {
        get(t, p, r) {
          if (p === "clipboard") return { writeText };
          return Reflect.get(t, p, r);
        },
      })
    );
  });
  afterEach(() => vi.unstubAllGlobals());

  it("shows the value, label, and hint", () => {
    render(<CopyField value="https://immich.fluxvale.app" label="Pod URL" hint="Share this" />);
    expect(screen.getByText("https://immich.fluxvale.app")).toBeInTheDocument();
    expect(screen.getByText("Pod URL")).toBeInTheDocument();
    expect(screen.getByText("Share this")).toBeInTheDocument();
  });

  it("masks the value until Reveal is toggled", async () => {
    const user = userEvent.setup();
    render(<CopyField value="sk-secret-12345" mask label="API key" />);
    expect(screen.getByText("•".repeat(15))).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Reveal" }));
    expect(screen.getByText("sk-secret-12345")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Hide" })).toBeInTheDocument();
  });

  it("copies the value to the clipboard", async () => {
    const user = userEvent.setup();
    render(<CopyField value="copyme" label="Token" />);
    await user.click(screen.getByRole("button", { name: "Copy Token" }));
    expect(writeText).toHaveBeenCalledWith("copyme");
  });

  it("uses a generic aria-label when no label is provided", () => {
    render(<CopyField value="something" />);
    expect(screen.getByRole("button", { name: "Copy value" })).toBeInTheDocument();
  });
});
