import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "./Button";
import {
  Drawer,
  DrawerClose,
  DrawerContent,
  DrawerDescription,
  DrawerFooter,
  DrawerHeader,
  DrawerTitle,
  DrawerTrigger,
} from "./Drawer";

const meta = {
  title: "Components/Drawer",
  component: Drawer,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Drawer>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Right: Story = {
  render: () => (
    <Drawer>
      <DrawerTrigger asChild>
        <Button variant="secondary">Edit environment variables</Button>
      </DrawerTrigger>
      <DrawerContent side="right">
        <DrawerHeader>
          <DrawerTitle>Environment variables</DrawerTitle>
          <DrawerDescription>
            These variables are injected into the pod at runtime.
          </DrawerDescription>
        </DrawerHeader>
        <div className="flex flex-col gap-2 text-sm text-content-muted">
          <code className="rounded bg-surface-sunken p-2 text-content">
            DATABASE_URL=postgres://flux:***@db.internal:5432/immich
          </code>
          <code className="rounded bg-surface-sunken p-2 text-content">
            REDIS_HOSTNAME=redis.internal
          </code>
        </div>
        <DrawerFooter>
          <DrawerClose asChild>
            <Button variant="ghost">Cancel</Button>
          </DrawerClose>
          <Button>Save changes</Button>
        </DrawerFooter>
      </DrawerContent>
    </Drawer>
  ),
};

export const Bottom: Story = {
  render: () => (
    <Drawer>
      <DrawerTrigger asChild>
        <Button variant="ghost">Quick actions</Button>
      </DrawerTrigger>
      <DrawerContent side="bottom" className="rounded-t-lg">
        <DrawerHeader>
          <DrawerTitle>Pod actions</DrawerTitle>
          <DrawerDescription>Choose an action for my-immich</DrawerDescription>
        </DrawerHeader>
        <DrawerFooter className="sm:flex-row sm:justify-center">
          <DrawerClose asChild>
            <Button variant="ghost">Restart</Button>
          </DrawerClose>
          <DrawerClose asChild>
            <Button variant="ghost">Stop</Button>
          </DrawerClose>
          <DrawerClose asChild>
            <Button variant="danger">Delete</Button>
          </DrawerClose>
        </DrawerFooter>
      </DrawerContent>
    </Drawer>
  ),
};
