import type { Meta, StoryObj } from "@storybook/react-vite";
import { PlanCard, type Plan } from "./PlanCard";

const meta = {
  title: "FluxVale/PlanCard",
  component: PlanCard,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof PlanCard>;

export default meta;
type Story = StoryObj<typeof meta>;

const starter: Plan = {
  id: "starter",
  name: "Starter",
  description: "For trying things out",
  price: "$0",
  cadence: "/mo",
  features: [
    { label: "1 active pod", included: true },
    { label: "1 GB RAM / 1 core", included: true },
    { label: "5 GB storage", included: true },
    { label: "Community support", included: true },
    { label: "Custom domains", included: false },
    { label: "Daily backups", included: false },
  ],
  ctaLabel: "Get started",
};

const pro: Plan = {
  id: "pro",
  name: "Pro",
  description: "For personal infrastructure",
  price: "$19",
  cadence: "/mo",
  featured: true,
  features: [
    { label: "10 active pods", included: true },
    { label: "16 GB RAM / 4 cores", included: true },
    { label: "100 GB storage", included: true },
    { label: "Email support", included: true },
    { label: "Custom domains", included: true },
    { label: "Daily backups (30d)", included: true },
  ],
  ctaLabel: "Upgrade to Pro",
};

const team: Plan = {
  id: "team",
  name: "Team",
  description: "For shared workspaces",
  price: "$49",
  cadence: "/mo",
  features: [
    { label: "Unlimited pods", included: true },
    { label: "64 GB RAM / 16 cores", included: true },
    { label: "500 GB storage", included: true },
    { label: "Priority support", included: true },
    { label: "Custom domains", included: true },
    { label: "Hourly backups (90d)", included: true },
  ],
  ctaLabel: "Upgrade to Team",
};

export const Default: Story = {
  args: {
    plan: pro,
    className: "w-80",
  },
};

export const PricingTable: Story = {
  args: { plan: pro },
  render: () => (
    <div className="grid w-[1100px] grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 lg:items-start">
      <PlanCard plan={starter} />
      <PlanCard plan={pro} />
      <PlanCard plan={team} />
    </div>
  ),
};

export const CurrentPlan: Story = {
  args: {
    plan: { ...pro, ctaLabel: "Current plan", ctaDisabled: true },
    className: "w-80",
  },
};
