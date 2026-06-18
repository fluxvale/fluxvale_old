import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "./Tabs";

describe("Tabs", () => {
  function setup(props = {}) {
    const onValueChange = vi.fn();
    render(
      <Tabs defaultValue="a" onValueChange={onValueChange} {...props}>
        <TabsList>
          <TabsTrigger value="a">A</TabsTrigger>
          <TabsTrigger value="b">B</TabsTrigger>
          <TabsTrigger value="c">C</TabsTrigger>
        </TabsList>
        <TabsContent value="a">A panel</TabsContent>
        <TabsContent value="b">B panel</TabsContent>
        <TabsContent value="c">C panel</TabsContent>
      </Tabs>
    );
    return { onValueChange };
  }

  it("shows the default panel and hides others", () => {
    setup();
    expect(screen.getByText("A panel")).toBeInTheDocument();
    expect(screen.queryByText("B panel")).not.toBeInTheDocument();
  });

  it("switches panels on trigger click", async () => {
    const user = userEvent.setup();
    const { onValueChange } = setup();
    await user.click(screen.getByText("B"));
    expect(onValueChange).toHaveBeenCalledWith("b");
    expect(screen.queryByText("A panel")).not.toBeInTheDocument();
    expect(screen.getByText("B panel")).toBeInTheDocument();
  });

  it("supports arrow-key navigation between triggers", async () => {
    const user = userEvent.setup();
    setup();
    screen.getByText("A").focus();
    await user.keyboard("{ArrowRight}");
    expect(screen.getByText("B")).toHaveFocus();
    await user.keyboard("{End}");
    expect(screen.getByText("C")).toHaveFocus();
    await user.keyboard("{ArrowLeft}");
    expect(screen.getByText("B")).toHaveFocus();
    await user.keyboard("{Home}");
    expect(screen.getByText("A")).toHaveFocus();
  });
});
