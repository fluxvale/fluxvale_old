import { describe, it, expect } from "vitest";
import { render, screen, fireEvent } from "@testing-library/react";
import { Avatar } from "./Avatar";

describe("Avatar", () => {
  it("renders initials for a two-word name", () => {
    render(<Avatar name="FluxVale Org" />);
    expect(screen.getByText("FO")).toBeInTheDocument();
  });

  it("renders the first two letters for a single-word name", () => {
    render(<Avatar name="Admin" />);
    expect(screen.getByText("AD")).toBeInTheDocument();
  });

  it("falls back to ? when name is empty/whitespace", () => {
    render(<Avatar name="   " />);
    expect(screen.getByText("?")).toBeInTheDocument();
  });

  it("renders an image when src is provided", () => {
    render(<Avatar src="/me.png" alt="Me" name="Me" />);
    const img = screen.getByRole("img");
    expect(img).toHaveAttribute("src", "/me.png");
    expect(img).toHaveAttribute("alt", "Me");
  });

  it("falls back to initials when the image errors", () => {
    render(<Avatar src="/missing.png" name="Broken User" />);
    const img = screen.getByRole("img");
    fireEvent.error(img);
    expect(screen.getByText("BU")).toBeInTheDocument();
    expect(screen.queryByRole("img")).not.toBeInTheDocument();
  });
});
