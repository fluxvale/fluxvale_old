import type { Meta, StoryObj } from "@storybook/react-vite";
import { useState } from "react";
import { RegionPicker } from "./RegionPicker";

const meta = {
  title: "FluxVale/RegionPicker",
  component: RegionPicker,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof RegionPicker>;

export default meta;
type Story = StoryObj<typeof meta>;

const regions = [
  { id: "us-east", tag: "us-east", label: "Virginia", city: "United States", recommended: true },
  { id: "us-west", tag: "us-west", label: "Oregon", city: "United States" },
  { id: "eu-west", tag: "eu-west", label: "Ireland", city: "Europe" },
  { id: "eu-central", tag: "eu-central", label: "Frankfurt", city: "Europe" },
  { id: "ap-south", tag: "ap-south", label: "Mumbai", city: "Asia Pacific" },
  {
    id: "ap-southeast",
    tag: "ap-southeast",
    label: "Singapore",
    city: "Asia Pacific",
    disabled: true,
  },
];

export const Default: Story = {
  args: { regions },
  render: () => {
    const [value, setValue] = useState("us-east");
    return (
      <RegionPicker
        className="w-full max-w-2xl"
        regions={regions}
        value={value}
        onChange={setValue}
      />
    );
  },
};

export const Uncontrolled: Story = {
  args: { regions },
  render: () => (
    <RegionPicker className="w-full max-w-2xl" regions={regions} defaultValue="eu-west" />
  ),
};
