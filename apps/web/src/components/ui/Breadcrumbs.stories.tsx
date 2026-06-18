import type { Meta, StoryObj } from "@storybook/react-vite";
import { Box, Folder, Home } from "lucide-react";
import { Breadcrumbs } from "./Breadcrumbs";

const meta = {
  title: "Components/Breadcrumbs",
  component: Breadcrumbs,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Breadcrumbs>;

export default meta;
type Story = StoryObj<typeof meta>;

export const PodDetail: Story = {
  args: { items: [{ label: "Home", href: "#" }] },
  render: () => (
    <Breadcrumbs
      className="w-full max-w-2xl"
      items={[
        { label: "Home", href: "/", icon: <Home className="h-3.5 w-3.5" /> },
        { label: "Pods", href: "/pods", icon: <Box className="h-3.5 w-3.5" /> },
        {
          label: "Backups",
          href: "/pods/my-immich/backups",
          icon: <Folder className="h-3.5 w-3.5" />,
        },
        { label: "snapshot-20260618" },
      ]}
    />
  ),
};

export const Plain: Story = {
  args: { items: [{ label: "Home", href: "#" }] },
  render: () => (
    <Breadcrumbs
      items={[
        { label: "Settings", href: "#" },
        { label: "Billing", href: "#" },
        { label: "Invoices" },
      ]}
    />
  ),
};
