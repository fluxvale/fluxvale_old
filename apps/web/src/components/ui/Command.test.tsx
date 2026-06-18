import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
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

describe("Command", () => {
  it("renders groups and items, filters by the query", async () => {
    const user = userEvent.setup();
    render(
      <Command>
        <CommandInput placeholder="Search…" />
        <CommandList>
          <CommandEmpty>No results</CommandEmpty>
          <CommandGroup heading="Apps">
            <CommandItem value="immich">Immich</CommandItem>
            <CommandItem value="nextcloud">Nextcloud</CommandItem>
          </CommandGroup>
          <CommandSeparator />
        </CommandList>
      </Command>
    );

    expect(screen.getByText("Immich")).toBeInTheDocument();
    await user.type(screen.getByPlaceholderText("Search…"), "next");
    expect(screen.getByText("Nextcloud")).toBeInTheDocument();
    expect(screen.queryByText("Immich")).not.toBeInTheDocument();
  });

  it("fires onSelect when an item is chosen", async () => {
    const user = userEvent.setup();
    const onSelect = vi.fn();
    render(
      <Command>
        <CommandInput placeholder="Search…" />
        <CommandList>
          <CommandGroup heading="A">
            <CommandItem value="x" onSelect={onSelect}>
              Run <CommandShortcut>⏎</CommandShortcut>
            </CommandItem>
          </CommandGroup>
        </CommandList>
      </Command>
    );
    await user.click(screen.getByText("Run"));
    expect(onSelect).toHaveBeenCalled();
  });

  it("CommandDialog renders its items when open", () => {
    render(
      <CommandDialog open onOpenChange={() => {}}>
        <CommandInput placeholder="Search…" />
        <CommandList>
          <CommandGroup heading="G">
            <CommandItem value="go">Go</CommandItem>
          </CommandGroup>
        </CommandList>
      </CommandDialog>
    );
    expect(screen.getByText("Go")).toBeInTheDocument();
  });
});
