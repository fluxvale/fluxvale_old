import type { Meta, StoryObj } from "@storybook/react-vite";
import { ToastProvider, useToast } from "./Toast";
import { Button } from "./Button";

const meta = {
  title: "Components/Toast",
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

function Trigger({
  label,
  tone,
}: {
  label: string;
  tone: "default" | "success" | "warning" | "danger";
}) {
  const { toast } = useToast();
  return (
    <Button
      variant={tone === "danger" ? "danger" : tone === "default" ? "primary" : "secondary"}
      onClick={() =>
        toast({
          tone,
          title:
            tone === "success"
              ? "Pod started"
              : tone === "danger"
                ? "Deployment failed"
                : tone === "warning"
                  ? "Disk almost full"
                  : "Heads up",
          description:
            tone === "success"
              ? "my-immich is now running at https://my-immich.fluxvale.app"
              : tone === "danger"
                ? "Image pull failed — check your registry credentials."
                : tone === "warning"
                  ? "Volume 'photos' is at 92% of 100 GB. Consider expanding."
                  : "Your trial ends in 3 days.",
        })
      }
    >
      {label}
    </Button>
  );
}

export const Default: Story = {
  render: () => (
    <ToastProvider>
      <Trigger label="Show toast" tone="default" />
    </ToastProvider>
  ),
};

export const Success: Story = {
  render: () => (
    <ToastProvider>
      <Trigger label="Pod started" tone="success" />
    </ToastProvider>
  ),
};

export const Warning: Story = {
  render: () => (
    <ToastProvider>
      <Trigger label="Disk almost full" tone="warning" />
    </ToastProvider>
  ),
};

export const Danger: Story = {
  render: () => (
    <ToastProvider>
      <Trigger label="Deployment failed" tone="danger" />
    </ToastProvider>
  ),
};

export const WithAction: Story = {
  render: () => (
    <ToastProvider>
      <ToastWithAction />
    </ToastProvider>
  ),
};

function ToastWithAction() {
  const { toast } = useToast();
  return (
    <Button
      variant="ghost"
      onClick={() =>
        toast({
          tone: "warning",
          title: "Backup failed for 'photos'",
          description: "Retrying in 5 minutes.",
          action: {
            label: "Retry now",
            onClick: () => alert("Retrying…"),
          },
        })
      }
    >
      Show with action
    </Button>
  );
}
