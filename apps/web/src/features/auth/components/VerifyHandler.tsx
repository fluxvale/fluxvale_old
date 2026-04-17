import { useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { api } from "@/api/client";
import { Icon } from "@/components/ui/Icon";
import { Spinner } from "@/components/ui/Spinner";
import { AuthLayout } from "./AuthLayout";

export function VerifyHandler() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const tokenRef = useRef<string | null>(null);
  const hasStarted = useRef(false);

  const [status, setStatus] = useState<"idle" | "pending" | "success" | "error">("idle");
  const [error, setError] = useState<Error | null>(null);

  // Capture token from URL on first render, then strip it for security
  const urlToken = searchParams.get("token");
  if (urlToken && !tokenRef.current) {
    tokenRef.current = urlToken;
    window.history.replaceState({}, "", "/auth/verify");
  }

  const token = tokenRef.current;

  useEffect(() => {
    if (!token || hasStarted.current) return;

    hasStarted.current = true;
    setStatus("pending");

    api.auth
      .verifyMagicLink(token)
      .then(() => {
        setStatus("success");
      })
      .catch((err) => {
        setError(err instanceof Error ? err : new Error("Verification failed"));
        setStatus("error");
      });
  }, [token]);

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
            <Icon name="x-circle" className="w-8 h-8 text-red-600" />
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

  if (status === "pending" || status === "success") {
    return (
      <AuthLayout title="Verifying...">
        <div className="text-center py-8">
          <Spinner size="lg" className="mx-auto mb-6" />
          <p className="text-slate-600">Verifying your magic link...</p>
        </div>
      </AuthLayout>
    );
  }

  if (status === "error" && error) {
    return (
      <AuthLayout title="Verification Failed">
        <div className="text-center">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <Icon name="exclamation-circle" className="w-8 h-8 text-red-600" />
          </div>
          <p className="text-slate-600 mb-6">
            {error instanceof Error ? error.message : "This magic link has expired or is invalid."}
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

  return null;
}
