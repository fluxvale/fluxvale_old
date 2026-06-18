import type { Meta, StoryObj } from "@storybook/react-vite";
import { Box, CreditCard, Cog, Database, Gauge, HelpCircle, Home } from "lucide-react";
import { Badge } from "./Badge";
import { Sidebar } from "./Sidebar";

const meta = {
  title: "Components/Sidebar",
  component: Sidebar,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Sidebar>;

export default meta;
type Story = StoryObj<typeof meta>;

const groups = [
  {
    items: [
      { key: "home", label: "Home", href: "#", icon: <Home className="h-4 w-4" />, active: true },
    ],
  },
  {
    label: "Workspace",
    items: [
      {
        key: "pods",
        label: "Pods",
        href: "#",
        icon: <Box className="h-4 w-4" />,
        badge: (
          <Badge variant="success" size="sm">
            12
          </Badge>
        ),
      },
      {
        key: "catalog",
        label: "App catalog",
        href: "#",
        icon: <Database className="h-4 w-4" />,
      },
      {
        key: "metrics",
        label: "Metrics",
        href: "#",
        icon: <Gauge className="h-4 w-4" />,
      },
    ],
  },
  {
    label: "Account",
    items: [
      { key: "billing", label: "Billing", href: "#", icon: <CreditCard className="h-4 w-4" /> },
      { key: "settings", label: "Settings", href: "#", icon: <Cog className="h-4 w-4" /> },
      {
        key: "support",
        label: "Support",
        href: "#",
        icon: <HelpCircle className="h-4 w-4" />,
        disabled: true,
      },
    ],
  },
];

export const Default: Story = {
  args: { groups },
  render: () => (
    <Sidebar
      className="h-[480px]"
      groups={groups}
      header={
        <div className="flex items-center gap-2 text-sm font-semibold text-content">
          <span className="grid h-7 w-7 place-items-center rounded-md bg-primary text-on-primary">
            F
          </span>
          FluxVale
        </div>
      }
      footer={<div className="text-xs text-content-muted">v0.1.0</div>}
    />
  ),
};

export const Collapsed: Story = {
  args: { groups },
  render: () => (
    <Sidebar
      className="h-[480px]"
      collapsed
      groups={groups}
      header={
        <div className="flex justify-center">
          <span className="grid h-7 w-7 place-items-center rounded-md bg-primary text-on-primary">
            F
          </span>
        </div>
      }
    />
  ),
};
