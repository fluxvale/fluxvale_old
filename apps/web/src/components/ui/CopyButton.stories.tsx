import type { Meta, StoryObj } from "@storybook/react-vite";
import { CopyButton } from "./CopyButton";

const meta = {
  title: "Components/CopyButton",
  component: CopyButton,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof CopyButton>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { value: "hidden-waterfall-4821", label: "subdomain" },
};

export const IconOnly: Story = {
  args: { value: "myapp.example.com", label: "domain name", showLabel: false },
  render: (args) => (
    <div className="flex items-center gap-2">
      <code className="font-mono text-sm text-content">myapp.example.com</code>
      <CopyButton {...args} className="rounded p-1.5 hover:bg-surface-sunken" />
    </div>
  ),
};

export const Small: Story = {
  args: { value: "abc-123", label: "ID", size: "sm" },
};
