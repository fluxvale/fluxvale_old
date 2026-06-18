import type { Preview } from "@storybook/react-vite";
import { withThemeByClassName } from "@storybook/addon-themes";
import "@/index.css";
import "./preview.css";

const preview: Preview = {
  parameters: {
    controls: {
      matchers: {
        color: /(background|color)$/i,
        date: /Date$/i,
      },
    },
  },
  decorators: [
    /**
     * Tailwind v4 class-based dark mode.
     *
     * The token system in `src/index.css` redefines every semantic CSS
     * variable under a `.dark` class, so components never need `dark:`
     * variants — flipping `.dark` on the root element recolors everything.
     *
     * `withThemeByClassName` is the canonical wiring from
     * `@storybook/addon-themes`: it owns the `theme` global + toolbar and
     * toggles only the theme classes on the parent element. Its default
     * `parentSelector` is `"html"`, which is what Tailwind's
     * `@custom-variant dark (&:where(.dark, .dark *))` matches against.
     *
     * Do NOT also declare a custom `globalTypes.theme` here — that would
     * re-introduce the collision between the addon's toolbar and a
     * hand-rolled one that left the class toggle unreliable.
     */
    withThemeByClassName({
      themes: {
        light: "",
        dark: "dark",
      },
      defaultTheme: "light",
    }),
  ],
};

export default preview;
