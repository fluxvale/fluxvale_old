import type { Meta, StoryObj } from "@storybook/react-vite";
import { SegmentedControl, SegmentedControlItem } from "./SegmentedControl";

const meta = {
  title: "Components/SegmentedControl",
  component: SegmentedControl,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof SegmentedControl>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  render: () => (
    <SegmentedControl defaultValue="monthly" aria-label="Billing period">
      <SegmentedControlItem value="monthly">Monthly</SegmentedControlItem>
      <SegmentedControlItem value="yearly">Yearly</SegmentedControlItem>
    </SegmentedControl>
  ),
};

export const View: Story = {
  render: () => (
    <SegmentedControl defaultValue="grid" aria-label="View mode">
      <SegmentedControlItem value="list">List</SegmentedControlItem>
      <SegmentedControlItem value="grid">Grid</SegmentedControlItem>
      <SegmentedControlItem value="compact">Compact</SegmentedControlItem>
    </SegmentedControl>
  ),
};

export const Small: Story = {
  render: () => (
    <SegmentedControl defaultValue="all" size="sm" aria-label="Filter">
      <SegmentedControlItem value="all">All</SegmentedControlItem>
      <SegmentedControlItem value="running">Running</SegmentedControlItem>
      <SegmentedControlItem value="stopped">Stopped</SegmentedControlItem>
    </SegmentedControl>
  ),
};
