import { cn } from "@/lib/utils";
import { Check, Copy } from "lucide-react";
import { useState, type HTMLAttributes, type ReactNode } from "react";

interface CodeBlockProps extends HTMLAttributes<HTMLDivElement> {
  code: string;
  language?: string;
  /** Optional filename shown in the header bar. */
  filename?: string;
  /** Show the "Copy" button. Defaults to true. */
  copyable?: boolean;
  /** Optional line-number gutter. Defaults to false. */
  showLineNumbers?: boolean;
  /** Render children instead of a raw <pre> — useful for highlighted output. */
  children?: ReactNode;
}

/**
 * Read-only code block with optional filename header and copy button.
 * For *editable* code, use `<Textarea>` with `font-mono`.
 *
 * Note: this component does NOT perform syntax highlighting. Wire it up
 * with `shiki` or `prism-react-renderer` if you need colorized output.
 */
export function CodeBlock({
  code,
  language,
  filename,
  copyable = true,
  showLineNumbers = false,
  children,
  className,
  ...props
}: CodeBlockProps) {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(code);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {
      // ignore — clipboard may be unavailable
    }
  };

  const lines = code.split("\n");

  return (
    <div
      className={cn("overflow-hidden rounded-md border border-border bg-surface-sunken", className)}
      {...props}
    >
      {(filename || copyable) && (
        <div className="flex items-center justify-between border-b border-border bg-surface px-3 py-1.5">
          <div className="flex items-center gap-2 text-xs text-content-muted">
            {filename && <span className="font-mono">{filename}</span>}
            {language && !filename && <span className="uppercase tracking-wide">{language}</span>}
          </div>
          {copyable && (
            <button
              type="button"
              onClick={handleCopy}
              className={cn(
                "inline-flex items-center gap-1.5 rounded px-2 py-1 text-xs text-content-muted transition-colors",
                "hover:bg-surface-raised hover:text-content",
                "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              )}
              aria-label="Copy code"
            >
              {copied ? (
                <>
                  <Check className="h-3.5 w-3.5 text-success" aria-hidden="true" />
                  Copied
                </>
              ) : (
                <>
                  <Copy className="h-3.5 w-3.5" aria-hidden="true" />
                  Copy
                </>
              )}
            </button>
          )}
        </div>
      )}
      {children ?? (
        <pre className="overflow-x-auto p-4 text-sm leading-relaxed">
          <code className="font-mono text-content">
            {showLineNumbers
              ? lines.map((line, i) => (
                  <div key={i} className="flex">
                    <span className="mr-4 inline-block w-8 shrink-0 select-none text-right text-content-subtle">
                      {i + 1}
                    </span>
                    <span className="whitespace-pre">{line || " "}</span>
                  </div>
                ))
              : code}
          </code>
        </pre>
      )}
    </div>
  );
}
