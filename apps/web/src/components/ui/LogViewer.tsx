import { cn } from "@/lib/utils";
import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Pause, Play, Search, Trash2 } from "lucide-react";
import type { HTMLAttributes } from "react";

export interface LogLine {
  id: string | number;
  /** ISO timestamp, or any pre-formatted string. */
  timestamp?: string;
  message: string;
  level?: "info" | "warn" | "error" | "debug";
}

interface LogViewerProps extends Omit<HTMLAttributes<HTMLDivElement>, "children"> {
  lines: LogLine[];
  /** Pauses auto-scroll-to-bottom when new lines arrive. Default: false (live). */
  paused?: boolean;
  onTogglePause?: (paused: boolean) => void;
  /** Optional clear handler. Hides the clear button if omitted. */
  onClear?: () => void;
  /** Show line numbers. Default: true. */
  showLineNumbers?: boolean;
  /** Show the search/filter bar. Default: true. */
  searchable?: boolean;
  /** Auto-scroll behaviour when new lines are appended. Default: true. */
  autoScroll?: boolean;
}

const levelColor: Record<NonNullable<LogLine["level"]>, string> = {
  info: "text-content-muted",
  warn: "text-warning",
  error: "text-danger",
  debug: "text-content-subtle",
};

/**
 * Streaming log viewer for pod logs. Auto-scrolls to the bottom on new
 * lines unless the user has scrolled up. Pass `paused` to stop tailing.
 */
export function LogViewer({
  lines,
  paused = false,
  onTogglePause,
  onClear,
  showLineNumbers = true,
  searchable = true,
  autoScroll = true,
  className,
  ...props
}: LogViewerProps) {
  const [query, setQuery] = useState("");
  const containerRef = useRef<HTMLDivElement>(null);
  const stickToBottom = useRef(autoScroll);

  // Track whether the user is at the bottom; if so, follow new lines.
  useLayoutEffect(() => {
    const el = containerRef.current;
    if (!el || !autoScroll) return;
    if (stickToBottom.current && !paused) {
      el.scrollTop = el.scrollHeight;
    }
  }, [lines, paused, autoScroll]);

  // Detect manual scroll-up to stop following.
  useEffect(() => {
    const el = containerRef.current;
    if (!el) return;
    const onScroll = () => {
      const atBottom = el.scrollHeight - el.scrollTop - el.clientHeight < 24;
      stickToBottom.current = atBottom;
    };
    el.addEventListener("scroll", onScroll, { passive: true });
    return () => el.removeEventListener("scroll", onScroll);
  }, []);

  const filtered = query
    ? lines.filter((l) => l.message.toLowerCase().includes(query.toLowerCase()))
    : lines;

  return (
    <div
      className={cn(
        "flex flex-col rounded-md border border-border bg-surface-sunken overflow-hidden",
        className
      )}
      {...props}
    >
      <div className="flex items-center gap-2 border-b border-border bg-surface px-3 py-1.5">
        {searchable && (
          <div className="flex flex-1 items-center gap-1.5 text-sm text-content-muted">
            <Search className="h-3.5 w-3.5" aria-hidden="true" />
            <input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Filter logs…"
              className="w-full bg-transparent text-sm text-content placeholder:text-content-subtle focus-visible:outline-none"
              aria-label="Filter logs"
            />
          </div>
        )}
        <div className="flex items-center gap-1">
          {onTogglePause && (
            <button
              type="button"
              onClick={() => onTogglePause(!paused)}
              aria-pressed={paused}
              className="inline-flex items-center gap-1.5 rounded px-2 py-1 text-xs text-content-muted hover:bg-surface-sunken hover:text-content focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              title={paused ? "Resume streaming" : "Pause streaming"}
            >
              {paused ? (
                <>
                  <Play className="h-3.5 w-3.5" aria-hidden="true" /> Resume
                </>
              ) : (
                <>
                  <Pause className="h-3.5 w-3.5" aria-hidden="true" /> Pause
                </>
              )}
            </button>
          )}
          {onClear && (
            <button
              type="button"
              onClick={onClear}
              className="inline-flex items-center gap-1.5 rounded px-2 py-1 text-xs text-content-muted hover:bg-surface-sunken hover:text-content focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              title="Clear logs"
            >
              <Trash2 className="h-3.5 w-3.5" aria-hidden="true" /> Clear
            </button>
          )}
        </div>
      </div>
      <div
        ref={containerRef}
        className="flex-1 overflow-y-auto p-2 font-mono text-xs leading-relaxed"
        role="log"
        aria-live="polite"
        aria-atomic="false"
      >
        {filtered.length === 0 ? (
          <div className="py-8 text-center text-content-subtle">
            {query ? "No lines match your filter." : "No log output yet."}
          </div>
        ) : (
          filtered.map((line, i) => (
            <div
              key={line.id}
              className={cn(
                "flex gap-2 px-1 py-0.5 hover:bg-surface-raised",
                line.level === "error" && "bg-danger/5"
              )}
            >
              {showLineNumbers && (
                <span className="w-8 shrink-0 select-none text-right text-content-subtle">
                  {i + 1}
                </span>
              )}
              {line.timestamp && (
                <span className="shrink-0 text-content-subtle">{line.timestamp}</span>
              )}
              <span
                className={cn(
                  "whitespace-pre-wrap break-all",
                  line.level ? levelColor[line.level] : "text-content"
                )}
              >
                {line.message}
              </span>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
