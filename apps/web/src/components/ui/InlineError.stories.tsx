import type { Meta, StoryObj } from "@storybook/react-vite";
import { InlineError } from "./InlineError";

const meta = {
  title: "Components/InlineError",
  component: InlineError,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof InlineError>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    children: "Subdomain may only contain letters, numbers, and hyphens.",
  },
};

export const WithoutIcon: Story = {
  args: {
    children: "Password must be at least 12 characters.",
    withIcon: false,
  },
};

export const InField: Story = {
  args: { children: "Hostnames may only contain letters, numbers, and hyphens." },
  render: () => (
    <div className="flex w-80 flex-col gap-1.5">
      <label htmlFor="demo" className="text-sm font-medium text-content">
        Subdomain
      </label>
      <input
        id="demo"
        defaultValue="invalid host!"
        aria-invalid
        className="h-10 rounded-md border border-danger bg-surface px-3 text-sm text-content focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-danger"
      />
      <InlineError>Hostnames may only contain letters, numbers, and hyphens.</InlineError>
    </div>
  ),
};
