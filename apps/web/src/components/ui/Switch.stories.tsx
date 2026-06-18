import type { Meta, StoryObj } from "@storybook/react-vite";
import { Switch } from "./Switch";

const meta = {
  title: "Components/Switch",
  component: Switch,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
  argTypes: {
    size: { control: "select", options: ["sm", "md"] },
    checked: { control: "boolean" },
  },
} satisfies Meta<typeof Switch>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Off: Story = {
  args: { checked: false, onCheckedChange: () => {}, label: "Public access" },
};

export const On: Story = {
  args: { checked: true, onCheckedChange: () => {}, label: "Public access" },
};

export const Sizes: Story = {
  args: { checked: true, onCheckedChange: () => {}, label: "Size variants" },
  render: () => (
    <div className="flex items-center gap-4">
      <Switch size="sm" checked onCheckedChange={() => {}} label="Small" />
      <Switch size="md" checked onCheckedChange={() => {}} label="Medium" />
    </div>
  ),
};

export const Disabled: Story = {
  args: { checked: false, onCheckedChange: () => {}, disabled: true, label: "Locked" },
};
