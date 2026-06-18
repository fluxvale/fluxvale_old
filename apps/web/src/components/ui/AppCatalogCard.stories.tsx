import type { Meta, StoryObj } from "@storybook/react-vite";
import { AppCatalogCard, type AppCatalogItem } from "./AppCatalogCard";

const meta = {
  title: "FluxVale/AppCatalogCard",
  component: AppCatalogCard,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof AppCatalogCard>;

export default meta;
type Story = StoryObj<typeof meta>;

const immich: AppCatalogItem = {
  id: "immich",
  name: "Immich",
  category: "Photos & Video",
  description:
    "Self-hosted photo and video backup with mobile sync, ML face recognition, and shared albums.",
  version: "1.120.2",
  license: "AGPL-3.0",
  stars: 50400,
};

export const Default: Story = {
  args: {
    app: immich,
    className: "w-80",
  },
};

export const Installed: Story = {
  args: {
    app: { ...immich, installed: true },
    className: "w-80",
  },
};

export const Grid: Story = {
  args: { app: immich },
  render: () => (
    <div className="grid w-[960px] grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
      <AppCatalogCard
        app={{
          id: "immich",
          name: "Immich",
          category: "Photos & Video",
          description:
            "Self-hosted photo and video backup with mobile sync and ML face recognition.",
          version: "1.120.2",
          license: "AGPL-3.0",
          stars: 50400,
          installed: true,
        }}
      />
      <AppCatalogCard
        app={{
          id: "nextcloud",
          name: "Nextcloud",
          category: "Files & Productivity",
          description:
            "Sync and share files, calendars, and contacts. Run your own private cloud office.",
          version: "30.0.4",
          license: "AGPL-3.0",
          stars: 28100,
        }}
      />
      <AppCatalogCard
        app={{
          id: "vaultwarden",
          name: "Vaultwarden",
          category: "Passwords & Security",
          description:
            "Lightweight Bitwarden-compatible server. Manage passwords, passkeys, and 2FA.",
          version: "1.33.0",
          license: "GPL-3.0",
          stars: 41200,
        }}
      />
    </div>
  ),
};
