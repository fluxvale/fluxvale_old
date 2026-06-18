import type { Meta, StoryObj } from "@storybook/react-vite";
import { CopyField } from "./CopyField";

const meta = {
  title: "FluxVale/CopyField",
  component: CopyField,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof CopyField>;

export default meta;
type Story = StoryObj<typeof meta>;

export const PodUrl: Story = {
  args: {
    label: "Pod URL",
    value: "https://my-immich.fluxvale.app",
    hint: "Share this link to access your Immich instance.",
    className: "w-96",
  },
};

export const ApiKey: Story = {
  args: {
    label: "API key",
    value: "fv_live_sk_4e7c9a3f8b2d1e6c5a4b3d2e1f0a9b8c7d6e5f4a",
    mask: true,
    hint: "Treat this like a password. You won't see it again.",
    className: "w-96",
  },
};

export const ConnectionString: Story = {
  args: {
    label: "Database URL",
    value: "postgres://flux:***@db.internal:5432/immich",
    hint: "Use this inside your pods to connect to the managed database.",
    className: "w-96",
  },
};

export const Inline: Story = {
  args: { value: "demo" },
  render: () => (
    <div className="flex w-[480px] flex-col gap-4">
      <CopyField label="Pod ID" value="pod_01HZX3F8K9Q4Y2J7N6M5P4R3T2" />
      <CopyField
        label="Public key"
        value="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEBp8sTxjQr9kGZKaL5j8V5lqbQYHnFw deploy@fluxvale"
        truncate={false}
      />
    </div>
  ),
};
