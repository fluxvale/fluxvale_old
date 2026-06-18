import type { Preview } from "@storybook/react-vite";
import { useEffect } from "react";
import "@/index.css";

/**
 * Dark mode decorator.
 *
 * `withThemeByClassName` from `@storybook/addon-themes` adds the class to
 * `<body>`, but in Storybook 10's preview iframe the `useEffect` that sets
 * the class is unreliable and the class often doesn't stick. We set
 * `.dark` directly on `<html>` (`document.documentElement`) instead — the
 * ancestor of every element, so CSS custom properties cascade correctly to
 * both the body background and all rendered components.
 */
const preview: Preview = {
  parameters: {
    controls: {
      matchers: {
        color: /(background|color)$/i,
        date: /Date$/i,
      },
    },
  },
  globalTypes: {
    theme: {
      name: "Theme",
      description: "Light / dark mode",
      defaultValue: "light",
      toolbar: {
        icon: "circlehollow",
        items: [
          { value: "light", icon: "sun", title: "Light" },
          { value: "dark", icon: "moon", title: "Dark" },
        ],
      },
    },
  },
  initialGlobals: {
    theme: "light",
  },
  decorators: [
    (Story, context) => {
      const theme = (context.globals.theme as string) || "light";
      useEffect(() => {
        document.documentElement.classList.toggle("dark", theme === "dark");
      }, [theme]);
      return Story();
    },
  ],
};

export default preview;
