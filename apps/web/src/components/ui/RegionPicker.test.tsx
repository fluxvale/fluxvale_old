import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { RegionPicker, type Region } from "./RegionPicker";

describe("RegionPicker", () => {
  const regions: Region[] = [
    { id: "us-east", label: "Virginia", tag: "US-East", city: "Virginia, USA", recommended: true },
    { id: "eu-west", label: "Frankfurt", tag: "EU-West" },
    { id: "ap-south", label: "Mumbai", tag: "AP-South", disabled: true },
  ];

  it("renders a radiogroup with each region, recommended and coming-soon badges", () => {
    render(<RegionPicker regions={regions} value="us-east" onChange={() => {}} />);
    expect(screen.getByRole("radiogroup")).toBeInTheDocument();
    expect(screen.getByText("US-East")).toBeInTheDocument();
    expect(screen.getByText("Virginia, USA")).toBeInTheDocument();
    expect(screen.getByText("Recommended")).toBeInTheDocument();
    expect(screen.getByText("Soon")).toBeInTheDocument();
  });

  it("marks the selected region and fires onChange on selection", async () => {
    const user = userEvent.setup();
    const onChange = vi.fn();
    render(<RegionPicker regions={regions} value="us-east" onChange={onChange} />);
    // radios are identified by their value (id), not the visible label text
    expect(screen.getByDisplayValue("us-east")).toBeChecked();
    await user.click(screen.getByDisplayValue("eu-west"));
    expect(onChange).toHaveBeenCalledWith("eu-west");
  });

  it("disables the disabled region", () => {
    render(<RegionPicker regions={regions} value="us-east" onChange={() => {}} />);
    expect(screen.getByDisplayValue("ap-south")).toBeDisabled();
  });
});
