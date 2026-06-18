import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "./Button";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "./Dialog";

const meta = {
  title: "Components/Dialog",
  component: Dialog,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Dialog>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  render: () => (
    <Dialog>
      <DialogTrigger asChild>
        <Button>Delete pod</Button>
      </DialogTrigger>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Delete pod "my-immich"?</DialogTitle>
          <DialogDescription>
            This will permanently delete the pod, its volumes, and all backups. This action cannot
            be undone.
          </DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="ghost">Cancel</Button>
          </DialogClose>
          <Button variant="danger">Delete forever</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  ),
};

export const LongContent: Story = {
  render: () => (
    <Dialog>
      <DialogTrigger asChild>
        <Button variant="secondary">View deploy plan</Button>
      </DialogTrigger>
      <DialogContent className="max-w-2xl">
        <DialogHeader>
          <DialogTitle>Deployment plan</DialogTitle>
          <DialogDescription>The following steps will run when you click Deploy.</DialogDescription>
        </DialogHeader>
        <ol className="flex flex-col gap-3 text-sm text-content-muted">
          <li>
            1. Pull image <code>immich:v1.120.2</code> from ghcr.io
          </li>
          <li>
            2. Provision 4 GB persistent volume in <code>us-east</code>
          </li>
          <li>3. Configure reverse proxy + TLS certificate</li>
          <li>4. Run database migrations</li>
          <li>5. Start container and wait for healthcheck</li>
        </ol>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="ghost">Close</Button>
          </DialogClose>
          <Button>Deploy now</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  ),
};
