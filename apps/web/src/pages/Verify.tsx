import { useEffect, useRef } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useVerifyMagicLink } from "../api/hooks";
import { AuthLayout } from "../components/layout/AuthLayout";

export function VerifyPage() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { mutate: verify, isPending, error } = useVerifyMagicLink();
  const hasVerified = useRef(false);

  const token = searchParams.get("token");

  useEffect(() => {
    if (token && !hasVerified.current) {
      hasVerified.current = true;
      verify(token, {
        onSuccess: () => {
          // Redirect to dashboard on successful verification
          navigate("/", { replace: true });
        },
      });
    }
  }, [token, verify, navigate]);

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

  if (isPending) {
    return (
      <AuthLayout title="Verifying...">
        <div className="flex flex-col items-center py-4">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-indigo-600 mb-4" />
          <p className="text-gray-600">Verifying your magic link...</p>
        </div>
      </AuthLayout>
    );
  }

  if (error) {
    return (
      <AuthLayout title="Verification Failed">
        <p className="text-gray-600">
          {error instanceof Error ? error.message : "This magic link has expired or is invalid."}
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

  return null; // Success case redirects in useEffect
}
