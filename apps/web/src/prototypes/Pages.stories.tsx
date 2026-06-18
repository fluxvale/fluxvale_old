import type { Meta, StoryObj } from "@storybook/react-vite";
import { useEffect, useRef } from "react";
import { useGlobals } from "storybook/preview-api";

/**
 * FluxVale page prototypes — standalone HTML designs served as static assets
 * and embedded via iframe so they render exactly as authored (their own CSS/JS
 * scope, no bleed into Storybook chrome). Edit the underlying `.html` files in
 * this folder to iterate; refresh the canvas to pick up changes.
 *
 * The prototypes run in a nested iframe with their own `<html>`, so the
 * Storybook toolbar's `.dark` class doesn't reach them. Each story's `render`
 * reads the `theme` global and forwards it to the iframe via `postMessage`;
 * `PrototypeFrame` applies it on mount, on reload, and on every toggle. The
 * prototypes' own floating toggle still works when viewed standalone.
 *
 * NOTE: `useGlobals()` is a Storybook preview hook and can only be called from
 * a decorator or the story `render` function (the hooks context is only active
 * there), so it lives in each story below — not inside `PrototypeFrame`.
 */
const meta = {
  title: "Pages/Prototypes",
  tags: ["autodocs"],
} satisfies Meta;

export default meta;

type Story = StoryObj;

function PrototypeFrame({
  src,
  title,
  theme,
}: {
  src: string;
  title: string;
  theme: "light" | "dark";
}) {
  const ref = useRef<HTMLIFrameElement>(null);

  useEffect(() => {
    const send = () =>
      ref.current?.contentWindow?.postMessage({ type: "fluxvale-theme", theme }, "*");
    send();
    const el = ref.current;
    const onLoad = () => send();
    el?.addEventListener("load", onLoad);
    return () => el?.removeEventListener("load", onLoad);
  }, [theme]);

  return (
    <iframe
      ref={ref}
      src={src}
      title={title}
      style={{ width: "100%", height: "100vh", border: "0", display: "block" }}
    />
  );
}

export const Dashboard: Story = {
  parameters: { layout: "fullscreen" },
  render: function Render() {
    const [globals] = useGlobals();
    const theme = globals.theme === "dark" ? "dark" : "light";
    return (
      <PrototypeFrame src="/prototypes/dashboard.html" title="Dashboard prototype" theme={theme} />
    );
  },
};

export const Marketing: Story = {
  parameters: { layout: "fullscreen" },
  render: function Render() {
    const [globals] = useGlobals();
    const theme = globals.theme === "dark" ? "dark" : "light";
    return (
      <PrototypeFrame src="/prototypes/marketing.html" title="Marketing prototype" theme={theme} />
    );
  },
};
