import { useState, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe } from "@/api/hooks";
import { LoginForm, LoginSuccess } from "@/features/auth";

export function LoginPage() {
  const [submitted, setSubmitted] = useState(false);
  const { data: user, isLoading } = useMe();
  const navigate = useNavigate();

  useEffect(() => {
    if (!isLoading && user) {
      navigate("/", { replace: true });
    }
  }, [user, isLoading, navigate]);

  if (isLoading) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="relative w-12 h-12">
          <div className="absolute inset-0 border-4 border-indigo-100 rounded-full" />
          <div className="absolute inset-0 border-4 border-indigo-600 rounded-full border-t-transparent animate-spin" />
        </div>
      </div>
    );
  }

  if (user) return null;

  if (submitted) {
    return <LoginSuccess />;
  }

  return <LoginForm onSuccess={() => setSubmitted(true)} />;
}
