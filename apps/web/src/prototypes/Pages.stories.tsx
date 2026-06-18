import type { Meta, StoryObj } from "@storybook/react-vite";

/**
 * FluxVale page prototypes — standalone HTML designs served as static assets
 * and embedded via iframe so they render exactly as authored (their own CSS/JS
 * scope, no bleed into Storybook chrome). Edit the underlying `.html` files in
 * this folder to iterate; refresh the canvas to pick up changes.
 */
const meta = {
  title: "Pages/Prototypes",
  tags: ["autodocs"],
} satisfies Meta;

export default meta;

type Story = StoryObj;

const iframeStyle: React.CSSProperties = {
  width: "100%",
  height: "100vh",
  border: "0",
  display: "block",
};

export const Dashboard: Story = {
  parameters: { layout: "fullscreen" },
  render: () => (
    <iframe src="/prototypes/dashboard.html" title="Dashboard prototype" style={iframeStyle} />
  ),
};

export const Marketing: Story = {
  parameters: { layout: "fullscreen" },
  render: () => (
    <iframe src="/prototypes/marketing.html" title="Marketing prototype" style={iframeStyle} />
  ),
};
