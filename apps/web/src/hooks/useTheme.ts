import { useCallback, useEffect, useState } from "react";

const STORAGE_KEY = "fluxvale-theme";

export type Theme = "light" | "dark";

/**
 * Reads the stored theme, falling back to the OS `prefers-color-scheme` setting
 * when the user hasn't chosen one yet.
 */
function getInitialTheme(): Theme {
  /* istanbul ignore next -- SSR guard; window is always defined in the browser/tests */
  if (typeof window === "undefined") return "light";
  try {
    const stored = window.localStorage?.getItem(STORAGE_KEY);
    if (stored === "light" || stored === "dark") return stored;
  } catch {
    // localStorage may be unavailable (private mode / some test envs) — fall through.
  }
  const prefersDark =
    typeof window.matchMedia === "function" &&
    window.matchMedia("(prefers-color-scheme: dark)").matches;
  return prefersDark ? "dark" : "light";
}

/**
 * Dark-mode controller. Toggles the `.dark` class on `<html>` (the variant
 * `index.css` resolves via `@custom-variant dark`) and persists the choice to
 * `localStorage`. An inline script in `index.html` applies the stored theme
 * before first paint to avoid a flash; this hook keeps React state in sync.
 */
export function useTheme() {
  const [theme, setThemeState] = useState<Theme>(getInitialTheme);

  useEffect(() => {
    const root = document.documentElement;
    root.classList.toggle("dark", theme === "dark");
    try {
      window.localStorage.setItem(STORAGE_KEY, theme);
    } catch {
      // localStorage may be unavailable (private mode) — keep the in-memory choice.
    }
  }, [theme]);

  const setTheme = useCallback((next: Theme) => setThemeState(next), []);
  const toggleTheme = useCallback(
    () => setThemeState((prev) => (prev === "dark" ? "light" : "dark")),
    []
  );

  return { theme, setTheme, toggleTheme };
}
