import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
import path from "path";

export default defineConfig({
  plugins: [react()],
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
    },
  },
  test: {
    globals: true,
    environment: "jsdom",
    setupFiles: ["./src/test/setup.ts"],
    coverage: {
      reporter: ["text", "json", "html"],
      reportsDirectory: "./coverage",
      exclude: [
        // Storybook is a dev sandbox, not shipped code — never count it.
        ".storybook/**",
        "src/prototypes/**",
        "**/*.stories.{ts,tsx,js,jsx,mjs}",
        // Generated OpenAPI types — not executable code, never count it.
        "src/api/types.ts",
      ],
    },
  },
});
