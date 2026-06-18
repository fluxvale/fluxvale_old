import type { Meta, StoryObj } from "@storybook/react-vite";
import { useState } from "react";
import { Cloud, Database, Globe, Server } from "lucide-react";
import { Button } from "./Button";
import {
  Command,
  CommandDialog,
  CommandEmpty,
  CommandGroup,
  CommandInput,
  CommandItem,
  CommandList,
  CommandSeparator,
  CommandShortcut,
} from "./Command";

const meta = {
  title: "Components/Command",
  component: Command,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Command>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Inline: Story = {
  render: () => (
    <Command className="h-72 w-96 border border-border shadow-lg">
      <CommandInput placeholder="Search apps, pods, settings…" />
      <CommandList>
        <CommandEmpty>No results found.</CommandEmpty>
        <CommandGroup heading="Apps">
          <CommandItem>
            <Cloud className="text-content-subtle" />
            <span>Immich</span>
            <CommandShortcut>Photos</CommandShortcut>
          </CommandItem>
          <CommandItem>
            <Database className="text-content-subtle" />
            <span>Nextcloud</span>
            <CommandShortcut>Files</CommandShortcut>
          </CommandItem>
          <CommandItem>
            <Globe className="text-content-subtle" />
            <span>Vaultwarden</span>
            <CommandShortcut>Passwords</CommandShortcut>
          </CommandItem>
        </CommandGroup>
        <CommandSeparator />
        <CommandGroup heading="Settings">
          <CommandItem>
            <Server className="text-content-subtle" />
            <span>Billing</span>
            <CommandShortcut>⌘B</CommandShortcut>
          </CommandItem>
          <CommandItem>
            <Server className="text-content-subtle" />
            <span>API keys</span>
            <CommandShortcut>⌘K A</CommandShortcut>
          </CommandItem>
        </CommandGroup>
      </CommandList>
    </Command>
  ),
};

export const Modal: Story = {
  render: () => {
    const [open, setOpen] = useState(false);
    return (
      <>
        <Button onClick={() => setOpen(true)}>Open command palette</Button>
        <p className="text-xs text-content-muted">
          (Tip: bind this to <kbd className="font-mono">⌘K</kbd> in your app shell)
        </p>
        <CommandDialog open={open} onOpenChange={setOpen}>
          <CommandInput placeholder="Type a command or search…" />
          <CommandList>
            <CommandEmpty>No results.</CommandEmpty>
            <CommandGroup heading="Quick actions">
              <CommandItem>
                <Cloud className="text-content-subtle" />
                <span>Deploy new pod</span>
                <CommandShortcut>⌘N</CommandShortcut>
              </CommandItem>
              <CommandItem>
                <Server className="text-content-subtle" />
                <span>Restart all pods</span>
              </CommandItem>
              <CommandItem>
                <Database className="text-content-subtle" />
                <span>Open latest backup</span>
              </CommandItem>
            </CommandGroup>
          </CommandList>
        </CommandDialog>
      </>
    );
  },
};
