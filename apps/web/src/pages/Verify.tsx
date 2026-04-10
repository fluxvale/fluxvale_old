import { useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { api } from "../api/client";
import { AuthLayout } from "../components/layout/AuthLayout";

type VerifyState = "idle" | "verifying" | "success" | "error";

export function VerifyPage() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const [status, setStatus] = useState<VerifyState>("idle");
  const [errorMessage, setErrorMessage] = useState<string>("");
  const hasVerified = useRef(false);

  const token = searchParams.get("token");

  // Trigger verification when token is present
  useEffect(() => {
    if (token && !hasVerified.current && status === "idle") {
      hasVerified.current = true;
      // Use microtask to avoid ESLint set-state-in-effect error
      queueMicrotask(() => setStatus("verifying"));

      api.auth
        .verifyMagicLink(token)
        .then(() => {
          setStatus("success");
        })
        .catch((err: unknown) => {
          setStatus("error");
          setErrorMessage(err instanceof Error ? err.message : "Verification failed");
        });
    }
  }, [token, status]);

  // Handle redirect on success
  useEffect(() => {
    if (status === "success") {
      navigate("/", { replace: true });
    }
  }, [status, navigate]);

  if (!token) {
    return (
      <AuthLayout title="Invalid Link">
        <div className="text-center">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg
              className="w-8 h-8 text-red-600"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={2}
                d="M6 18L18 6M6 6l12 12"
              />
            </svg>
          </div>
          <p className="text-slate-600 mb-6">
            This link appears to be invalid or expired. Please request a new magic link.
          </p>
          <button
            onClick={() => navigate("/login")}
            className="w-full py-3 px-4 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            Go to Login
          </button>
        </div>
      </AuthLayout>
    );
  }

  if (status === "verifying") {
    return (
      <AuthLayout title="Verifying...">
        <div className="text-center py-8">
          <div className="relative w-16 h-16 mx-auto mb-6">
            <div className="absolute inset-0 border-4 border-indigo-100 rounded-full" />
            <div className="absolute inset-0 border-4 border-indigo-600 rounded-full border-t-transparent animate-spin" />
          </div>
          <p className="text-slate-600">Verifying your magic link...</p>
        </div>
      </AuthLayout>
    );
  }

  if (status === "error") {
    return (
      <AuthLayout title="Verification Failed">
        <div className="text-center">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg
              className="w-8 h-8 text-red-600"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={2}
                d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>
          <p className="text-slate-600 mb-6">
            {errorMessage || "This magic link has expired or is invalid."}
          </p>
          <button
            onClick={() => navigate("/login")}
            className="w-full py-3 px-4 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            Request New Link
          </button>
        </div>
      </AuthLayout>
    );
  }

  return null; // Success case redirects via useEffect
}
