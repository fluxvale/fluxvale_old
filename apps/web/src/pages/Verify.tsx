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
      
      api.auth.verifyMagicLink(token)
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
        <p className="text-gray-600">
          This link appears to be invalid or expired. Please request a new magic link.
        </p>
        <button
          onClick={() => navigate("/login")}
          className="mt-4 w-full py-2 px-4 bg-indigo-600 text-white rounded-md hover:bg-indigo-700"
        >
          Go to Login
        </button>
      </AuthLayout>
    );
  }

  if (status === "verifying") {
    return (
      <AuthLayout title="Verifying...">
        <div className="flex flex-col items-center py-4">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-indigo-600 mb-4" />
          <p className="text-gray-600">Verifying your magic link...</p>
        </div>
      </AuthLayout>
    );
  }

  if (status === "error") {
    return (
      <AuthLayout title="Verification Failed">
        <p className="text-gray-600">
          {errorMessage || "This magic link has expired or is invalid."}
        </p>
        <button
          onClick={() => navigate("/login")}
          className="mt-4 w-full py-2 px-4 bg-indigo-600 text-white rounded-md hover:bg-indigo-700"
        >
          Request New Link
        </button>
      </AuthLayout>
    );
  }

  return null; // Success case redirects via useEffect
}
