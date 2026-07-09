import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { Globe } from "lucide-react";
import { useCreateDomain } from "@/api/hooks";
import { Button } from "@/components/ui/Button";
import { Input } from "@/components/ui/Input";
import { Alert } from "@/components/ui/Alert";
import { CopyField } from "@/components/ui/CopyField";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/Dialog";

// Mirrors the backend's name validation (domain.ex): lowercase letters,
// digits, dots, and hyphens, 1–253 chars.
const domainSchema = z.object({
  name: z
    .string()
    .min(1, "Domain is required")
    .max(253, "Domain must be 253 characters or fewer")
    .regex(/^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$/, "Use lowercase letters, digits, dots, and hyphens"),
});

type DomainFormData = z.infer<typeof domainSchema>;

interface AddDomainDialogProps {
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
  podId: string;
  /** The pod's built-in hostname, used to derive the CNAME target. */
  cnameTarget: string;
}

/**
 * Modal for attaching a custom domain to a pod. Collects the domain name,
 * shows the CNAME the user must configure, and creates the domain in the
 * `pending` state (verified separately via the Verify action).
 */
export function AddDomainDialog({
  isOpen,
  onOpenChange,
  podId,
  cnameTarget,
}: AddDomainDialogProps) {
  const createDomain = useCreateDomain();

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors, isSubmitting },
  } = useForm<DomainFormData>({
    resolver: zodResolver(domainSchema),
    defaultValues: { name: "" },
  });

  const onSubmit = async (data: DomainFormData) => {
    await createDomain.mutateAsync({ name: data.name, pod_id: podId });
    handleOpenChange(false);
  };

  // Every close path (submit, Cancel button, Escape, X, backdrop) funnels
  // through here so the form is always reset. Resetting on open too is a
  // harmless no-op that keeps the input clean across reopens. The mutation is
  // also reset so a stale create error doesn't reappear when reopening.
  const handleOpenChange = (open: boolean) => {
    reset({ name: "" });
    createDomain.reset();
    onOpenChange(open);
  };

  return (
    <Dialog open={isOpen} onOpenChange={handleOpenChange}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Add custom domain</DialogTitle>
          <DialogDescription>
            Point your own domain at this pod. We'll provision a TLS certificate automatically once
            DNS verifies.
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSubmit(onSubmit)} className="flex flex-col gap-4">
          <Input
            label="Domain name"
            placeholder="myapp.example.com"
            leadingIcon={<Globe className="h-4 w-4" aria-hidden="true" />}
            error={errors.name?.message}
            {...register("name")}
          />

          <div className="flex flex-col gap-1.5">
            <p className="text-sm text-content-muted">
              Add a <code className="font-mono">CNAME</code> record pointing your domain to:
            </p>
            <CopyField value={cnameTarget} label="CNAME target" />
            <p className="text-xs text-content-muted">
              Once the DNS record is in place, click "Verify DNS" on the domain.
            </p>
          </div>

          {createDomain.isError && (
            <Alert variant="danger">
              {createDomain.error instanceof Error && createDomain.error.message
                ? createDomain.error.message
                : "Failed to add domain. Please try again."}
            </Alert>
          )}

          <DialogFooter>
            <Button
              type="button"
              variant="ghost"
              onClick={() => handleOpenChange(false)}
              disabled={isSubmitting}
            >
              Cancel
            </Button>
            <Button type="submit" isLoading={isSubmitting} loadingText="Adding...">
              Add domain
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
