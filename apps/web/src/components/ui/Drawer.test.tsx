import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import {
  Drawer,
  DrawerContent,
  DrawerDescription,
  DrawerFooter,
  DrawerHeader,
  DrawerTitle,
} from "./Drawer";

describe("Drawer", () => {
  it("renders the drawer content from the right by default with a close button", () => {
    render(
      <Drawer defaultOpen>
        <DrawerContent>
          <DrawerHeader>
            <DrawerTitle>Edit region</DrawerTitle>
            <DrawerDescription>Pick a region.</DrawerDescription>
          </DrawerHeader>
          <DrawerFooter />
        </DrawerContent>
      </Drawer>
    );
    expect(screen.getByText("Edit region")).toBeInTheDocument();
    expect(screen.getByLabelText("Close")).toBeInTheDocument();
  });

  it("supports a left-side drawer and hideClose", () => {
    render(
      <Drawer defaultOpen>
        <DrawerContent side="left" hideClose>
          body
        </DrawerContent>
      </Drawer>
    );
    // Drawer content renders in a portal (document.body), not the container.
    expect(screen.getByText("body")).toBeInTheDocument();
    expect(screen.queryByLabelText("Close")).not.toBeInTheDocument();
  });
});
