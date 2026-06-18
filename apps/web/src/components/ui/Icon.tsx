const paths = {
  "check-circle": "M5 13l4 4L19 7",
  "chevron-right": "M9 5l7 7-7 7",
  "exclamation-circle": "M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z",
  "eye-off":
    "M13.875 18.825A10.05 10.05 0 0112 19c-4.478 0-8.268-2.943-9.543-7a9.97 9.97 0 011.563-3.029m5.858.908a3 3 0 114.243 4.243M9.878 9.878l4.242 4.242M9.88 9.88l-3.29-3.29m7.532 7.532l3.29 3.29M3 3l3.59 3.59m0 0A9.953 9.953 0 0112 5c4.478 0 8.268 2.943 9.543 7a10.025 10.025 0 01-4.132 5.411m0 0L21 21",
  "eye-on":
    "M15 12a3 3 0 11-6 0 3 3 0 016 0z M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z",
  home: "M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6",
  lightning: "M13 10V3L4 14h7v7l9-11h-7z",
  "log-in":
    "M11 16l-4-4m0 0l4-4m-4 4h14m-5 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h7a3 3 0 013 3v1",
  "log-out":
    "M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1",
  package:
    "M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10",
  plus: "M12 4v16m8-8H4",
  "sign-in":
    "M11 16l-4-4m0 0l4-4m-4 4h14m-5 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h7a3 3 0 013 3v1",
  spinner:
    "M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z",
  time: "M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z",
  "warning-triangle":
    "M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L4.082 16.5c-.77.833.192 2.5 1.732 2.5z",
  "wifi-off":
    "M5.636 5.636a9 9 0 0112.728 12.728M2.101 9.344a13.005 13.005 0 011.26-2.282 13.005 13.005 0 012.885-2.882M6.379 13.621a9.004 9.004 0 015.621-1.621 9.004 9.004 0 013.215.598M12 19l.621-.621A2.998 2.998 0 0012 19zm0 0v.01",
  "x-circle": "M6 18L18 6M6 6l12 12",
} as const;

export type IconName = keyof typeof paths;

interface IconProps {
  name: IconName;
  className?: string;
  /** Accessibility label - when provided, icon is treated as meaningful (not decorative) */
  "aria-label"?: string;
  /** Set to true for decorative icons that should be hidden from screen readers */
  "aria-hidden"?: boolean | "true" | "false";
}

/**
 * @deprecated Use `lucide-react` icons instead. This hand-rolled set is frozen —
 * do not add new icons or new usages. Existing consumers are being migrated to
 * `lucide-react` under epic `fluxvale-ma6`; this file will be removed once all
 * consumers are migrated (tracked in `fluxvale-ma6.10`).
 */
export function Icon({
  name,
  className = "w-5 h-5",
  "aria-label": ariaLabel,
  "aria-hidden": ariaHidden,
}: IconProps) {
  // Determine aria-hidden: explicit prop takes precedence, otherwise hide if no label
  const isHidden =
    ariaHidden !== undefined ? ariaHidden === true || ariaHidden === "true" : !ariaLabel;

  if (name === "spinner") {
    return (
      <svg
        className={className}
        fill="none"
        viewBox="0 0 24 24"
        aria-hidden={isHidden}
        {...(!isHidden && ariaLabel ? { "aria-label": ariaLabel } : {})}
      >
        <circle
          className="opacity-25"
          cx="12"
          cy="12"
          r="10"
          stroke="currentColor"
          strokeWidth="4"
        />
        <path className="opacity-75" fill="currentColor" d={paths[name]} />
      </svg>
    );
  }

  // Some icons have multiple paths separated by space
  const pathData = paths[name];
  const pathElements = pathData.includes(" M") ? pathData.split(" M") : [pathData];

  return (
    <svg
      className={className}
      fill="none"
      viewBox="0 0 24 24"
      stroke="currentColor"
      aria-hidden={isHidden}
      {...(!isHidden && ariaLabel ? { "aria-label": ariaLabel } : {})}
    >
      {pathElements.map((path, index) => (
        <path
          key={index}
          strokeLinecap="round"
          strokeLinejoin="round"
          strokeWidth={2}
          d={index === 0 ? path : "M" + path}
        />
      ))}
    </svg>
  );
}
