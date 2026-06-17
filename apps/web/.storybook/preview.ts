import type { Preview } from "@storybook/react-vite";
import "@/index.css";

const preview: Preview = {
  parameters: {
    controls: {
      matchers: {
        color: /(background|color)$/i,
        date: /Date$/i,
      },
    },
  },
  initialGlobals: {
    theme: "light",
  },
  themes: {
    default: "light",
    property: "class",
    list: [
      { name: "light", class: "", color: "#ffffff" },
      { name: "dark", class: "dark", color: "#0f172a" },
    ],
  },
};

export default preview;
