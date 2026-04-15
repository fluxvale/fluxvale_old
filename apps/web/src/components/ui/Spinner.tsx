interface SpinnerProps {
  size?: "sm" | "md" | "lg";
  className?: string;
  label?: string;
}

const sizeClasses = {
  sm: "w-5 h-5",
  md: "w-12 h-12",
  lg: "w-16 h-16",
} as const;

export function Spinner({ size = "md", className = "", label = "Loading" }: SpinnerProps) {
  return (
    <div role="status" aria-label={label} className={`relative ${sizeClasses[size]} ${className}`}>
      <div className="absolute inset-0 border-4 border-indigo-100 rounded-full" />
      <div className="absolute inset-0 border-4 border-indigo-600 rounded-full border-t-transparent animate-spin" />
    </div>
  );
}
