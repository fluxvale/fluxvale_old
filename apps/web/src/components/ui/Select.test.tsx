import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import {
  Select,
  SelectContent,
  SelectGroup,
  SelectItem,
  SelectLabel,
  SelectSeparator,
  SelectTrigger,
  SelectValue,
} from "./Select";

describe("Select", () => {
  it("renders the trigger with a placeholder", () => {
    render(
      <Select>
        <SelectTrigger>
          <SelectValue placeholder="Pick a region" />
        </SelectTrigger>
        <SelectContent>
          <SelectItem value="us">US East</SelectItem>
        </SelectContent>
      </Select>
    );
    expect(screen.getByText("Pick a region")).toBeInTheDocument();
    expect(screen.getByRole("combobox")).toBeInTheDocument();
  });

  it("renders open content (defaultOpen) with grouped items and a separator", () => {
    const onValueChange = vi.fn();
    render(
      <Select defaultOpen onValueChange={onValueChange}>
        <SelectTrigger>
          <SelectValue placeholder="Pick" />
        </SelectTrigger>
        <SelectContent>
          <SelectGroup>
            <SelectLabel>Regions</SelectLabel>
            <SelectItem value="us">US East</SelectItem>
            <SelectItem value="eu">EU West</SelectItem>
          </SelectGroup>
          <SelectSeparator />
          <SelectItem value="ap" inset>
            AP South
          </SelectItem>
        </SelectContent>
      </Select>
    );

    // Content renders in a portal; the items are queryable in document.
    expect(screen.getByText("Regions")).toBeInTheDocument();
    expect(screen.getByText("US East")).toBeInTheDocument();
    expect(screen.getByText("EU West")).toBeInTheDocument();
    expect(screen.getByText("AP South")).toBeInTheDocument();
  });
});
