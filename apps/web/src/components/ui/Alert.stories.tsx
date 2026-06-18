import type { Meta, StoryObj } from "@storybook/react-vite";
import { Alert } from "./Alert";

const meta = {
  title: "Components/Alert",
  component: Alert,
  parameters: { layout: "padded" },
  tags: ["autodocs"],
  argTypes: {
    variant: {
      control: "select",
      options: ["info", "success", "warning", "danger", "neutral"],
    },
  },
} satisfies Meta<typeof Alert>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Info: Story = {
  args: {
    variant: "info",
    title: "Deployment queued",
    children: "Your pod will be live in about 30 seconds.",
  },
};

export const Success: Story = {
  args: {
    variant: "success",
    title: "Backup complete",
    children: "Snapshot saved to us-east-1 at 04:00 UTC.",
  },
};

export const Warning: Story = {
  args: {
    variant: "warning",
    title: "Approaching storage limit",
    children: "This pod has used 86% of its allotted disk.",
  },
};

export const Danger: Story = {
  args: {
    variant: "danger",
    title: "Deployment failed",
    children: "The container exited with code 137. Check the logs for details.",
  },
};
