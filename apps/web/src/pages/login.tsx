import { useState, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe } from "@/api/hooks";
import { Spinner } from "@/components/ui/Spinner";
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
        <Spinner />
      </div>
    );
  }

  if (user) return null;

  if (submitted) {
    return <LoginSuccess />;
  }

  return <LoginForm onSuccess={() => setSubmitted(true)} />;
}
