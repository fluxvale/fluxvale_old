import type { Meta, StoryObj } from "@storybook/react-vite";
import { PackageOpen, Search } from "lucide-react";
import { Button } from "./Button";
import { EmptyState } from "./EmptyState";

const meta = {
  title: "Components/EmptyState",
  component: EmptyState,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof EmptyState>;

export default meta;
type Story = StoryObj<typeof meta>;

export const NoPods: Story = {
  args: { title: "No pods yet" },
  render: () => (
    <EmptyState
      className="w-[480px]"
      icon={<PackageOpen className="h-6 w-6" />}
      title="No pods yet"
      description="Deploy your first open-source app — Immich, Nextcloud, Vaultwarden — in under a minute."
      action={<Button>Deploy a pod</Button>}
    />
  ),
};

export const NoSearchResults: Story = {
  args: { title: "No results" },
  render: () => (
    <EmptyState
      className="w-[480px]"
      icon={<Search className="h-6 w-6" />}
      title="No results for 'jellyfin'"
      description="Try a different search term, or browse the full catalog."
      action={<Button variant="secondary">Browse catalog</Button>}
    />
  ),
};

export const NoAction: Story = {
  args: { title: "No billing history yet" },
  render: () => (
    <EmptyState
      className="w-[480px]"
      title="No billing history yet"
      description="Invoices will appear here after your first paid month."
    />
  ),
};
