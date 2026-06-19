import { useState } from "react";
import { useForm, Controller } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useNavigate } from "react-router-dom";
import { useQueryClient } from "@tanstack/react-query";
import type { ClusterAttributes, CreatePodPayload } from "@/api/pod-types";
import { useCreatePod, useDeployPod, useClusters } from "@/api/hooks";
import { PodEnvVarEditor } from "./PodEnvVarEditor";
import { cn } from "@/lib/utils";
import { Input } from "@/components/ui/Input";
import { Button } from "@/components/ui/Button";
import { Alert } from "@/components/ui/Alert";
import { InlineError } from "@/components/ui/InlineError";
import { Slider } from "@/components/ui/Slider";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/Select";

// Docker image format: [registry/]name[:tag|@digest]
// Allows: nginx, nginx:latest, myregistry.io/user/nginx:v1.2.3, nginx@sha256:abc123
const dockerImageRegex =
  /^(?:[a-zA-Z0-9](?:[a-zA-Z0-9._-]*[a-zA-Z0-9])?\/)*[a-zA-Z0-9](?:[a-zA-Z0-9._-]*[a-zA-Z0-9])?(?::[a-zA-Z0-9._-]+|@[a-zA-Z0-9]+:[a-fA-F0-9]+)?$/;

const createPodSchema = z.object({
  name: z.string().min(1, "Name is required"),
  image: z
    .string()
    .min(1, "Docker image is required")
    .regex(
      dockerImageRegex,
      "Invalid Docker image format. Examples: nginx, nginx:alpine, myregistry.io/myapp:v1.0"
    ),
  port: z.number().int().min(1).max(65535),
  cpu_cores: z.number().min(0.25).max(4.0).step(0.25),
  memory_mb: z.number().int(),
  storage_gb: z.number().int().min(0),
  cluster_id: z.string().uuid("Please select a cluster"),
  env_vars: z.record(z.string()),
});

type CreatePodFormData = z.infer<typeof createPodSchema>;

const memoryOptions = [128, 256, 512, 1024, 2048];
const storageOptions = [
  { label: "None", value: 0 },
  { label: "1 GB", value: 1 },
  { label: "2 GB", value: 2 },
  { label: "5 GB", value: 5 },
  { label: "10 GB", value: 10 },
];

interface CreatePodFormProps {
  className?: string;
}

export function CreatePodForm({ className }: CreatePodFormProps) {
  const navigate = useNavigate();
  const createPod = useCreatePod();
  const { data: clusters, isLoading: clustersLoading, error: clustersError } = useClusters();

  const {
    register,
    handleSubmit,
    watch,
    setValue,
    control,
    formState: { errors, isSubmitting },
  } = useForm<CreatePodFormData>({
    resolver: zodResolver(createPodSchema),
    defaultValues: {
      name: "",
      image: "",
      port: 80,
      cpu_cores: 0.5,
      memory_mb: 256,
      storage_gb: 0,
      cluster_id: "",
      env_vars: {},
    },
  });

  const [hasEnvVarError, setHasEnvVarError] = useState(false);

  const queryClient = useQueryClient();
  const deployPod = useDeployPod();

  const onSubmit = async (data: CreatePodFormData) => {
    // Step 1: Create the pod (saves to database)
    // Backend auto-generates slug and subdomain
    const newPod = await createPod.mutateAsync(data as CreatePodPayload);
    const createdPodId = newPod?.data?.id;

    /* istanbul ignore if -- defensive: the backend contract guarantees a pod id;
       this branch is unreachable without a malformed create response, and exercising
       it would throw inside RHF's async handleSubmit (an unhandled rejection). */
    if (!createdPodId) {
      throw new Error("Failed to create pod: no pod ID returned");
    }

    // Step 2: Deploy to Kubernetes (creates actual K8s resources)
    try {
      await deployPod.mutateAsync(createdPodId);

      // Step 3: Wait for cache invalidation before navigating
      await queryClient.invalidateQueries({ queryKey: ["pods"] });
      navigate("/pods");
    } catch {
      // Deployment failed - pod record is kept in database for retry/debugging
      // Navigate to pod detail where user can see error state and retry deploy
      // The pod remains in "pending" state until successfully deployed or deleted
      await queryClient.invalidateQueries({ queryKey: ["pods", createdPodId] });
      navigate(`/pods/${createdPodId}`);
      // Error state is tracked by the deployPod mutation's error state
    }
  };

  const submitDisabled = isSubmitting || createPod.isPending || hasEnvVarError;
  const submitLabel =
    isSubmitting || createPod.isPending
      ? "Creating..."
      : hasEnvVarError
        ? "Fix duplicate env vars"
        : "Create Pod";

  return (
    <form onSubmit={handleSubmit(onSubmit)} className={cn("space-y-6", className)}>
      {/* Name */}
      <Input
        label="Pod Name"
        placeholder="My Application"
        error={errors.name?.message}
        {...register("name")}
      />

      {/* Image */}
      <Input
        label="Docker Image"
        placeholder="nginx:alpine"
        error={errors.image?.message}
        {...register("image")}
      />

      {/* Port */}
      <Input
        label="Container Port"
        type="number"
        min={1}
        max={65535}
        error={errors.port?.message}
        {...register("port", { valueAsNumber: true })}
      />

      {/* Cluster */}
      <div className="flex flex-col gap-1.5">
        <label htmlFor="cluster_id" className="text-sm font-medium text-content">
          Cluster
        </label>
        <Controller
          name="cluster_id"
          control={control}
          render={({ field }) => (
            <Select
              value={field.value}
              onValueChange={field.onChange}
              disabled={clustersLoading || !!clustersError}
            >
              <SelectTrigger
                id="cluster_id"
                aria-label="Cluster"
                className={cn(errors.cluster_id && "border-danger")}
              >
                <SelectValue
                  placeholder={
                    clustersLoading
                      ? "Loading..."
                      : clustersError
                        ? "Error loading clusters"
                        : "Select a cluster"
                  }
                />
              </SelectTrigger>
              <SelectContent>
                {clusters?.map((cluster: ClusterAttributes) => (
                  <SelectItem key={cluster.id} value={cluster.id}>
                    {cluster.name} ({cluster.region})
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          )}
        />
        {clustersError && (
          <Alert variant="danger" className="mt-2">
            Failed to load clusters. Please check your connection and try again.
          </Alert>
        )}
        {errors.cluster_id && (
          <InlineError className="mt-1">{errors.cluster_id.message}</InlineError>
        )}
      </div>

      {/* Resources */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        {/* CPU */}
        <div className="flex flex-col gap-1.5">
          <label htmlFor="cpu_cores" className="text-sm font-medium text-content">
            CPU Cores
          </label>
          <Input
            id="cpu_cores"
            type="number"
            step={0.25}
            min={0.25}
            max={4}
            {...register("cpu_cores", { valueAsNumber: true })}
          />
          <Slider
            className="mt-2"
            thumbAriaLabel="CPU cores"
            min={0.25}
            max={4}
            step={0.25}
            value={[watch("cpu_cores")]}
            onValueChange={([v]) => setValue("cpu_cores", v)}
          />
        </div>

        {/* Memory */}
        <div className="flex flex-col gap-1.5">
          <label htmlFor="memory_mb" className="text-sm font-medium text-content">
            Memory (MB)
          </label>
          <Controller
            name="memory_mb"
            control={control}
            render={({ field }) => (
              <Select value={String(field.value)} onValueChange={(v) => field.onChange(Number(v))}>
                <SelectTrigger id="memory_mb" aria-label="Memory (MB)">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {memoryOptions.map((opt) => (
                    <SelectItem key={opt} value={String(opt)}>
                      {opt} MB
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            )}
          />
        </div>

        {/* Storage */}
        <div className="flex flex-col gap-1.5">
          <label htmlFor="storage_gb" className="text-sm font-medium text-content">
            Storage
          </label>
          <Controller
            name="storage_gb"
            control={control}
            render={({ field }) => (
              <Select value={String(field.value)} onValueChange={(v) => field.onChange(Number(v))}>
                <SelectTrigger id="storage_gb" aria-label="Storage">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {storageOptions.map((opt) => (
                    <SelectItem key={opt.value} value={String(opt.value)}>
                      {opt.label}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            )}
          />
          <p className="text-xs text-content-muted">Persistent storage for your application data</p>
        </div>
      </div>

      {/* Environment Variables */}
      <div className="flex flex-col gap-1.5">
        <label className="text-sm font-medium text-content">Environment Variables</label>
        <Controller
          name="env_vars"
          control={control}
          render={({ field }) => (
            <PodEnvVarEditor
              value={field.value}
              onChange={field.onChange}
              onErrorChange={setHasEnvVarError}
              error={errors.env_vars?.message?.toString()}
            />
          )}
        />
      </div>

      {/* Error message */}
      {(createPod.isError || deployPod.isError) && (
        <Alert variant="danger">
          {createPod.isError
            ? createPod.error instanceof Error && createPod.error.message
              ? createPod.error.message
              : "Failed to create pod. Please try again."
            : deployPod.error instanceof Error && deployPod.error.message
              ? deployPod.error.message
              : "Failed to deploy pod. Please try again."}
        </Alert>
      )}

      {/* Submit */}
      <div className="flex items-center gap-4">
        <Button type="submit" disabled={submitDisabled}>
          {submitLabel}
        </Button>
        <Button type="button" variant="secondary" onClick={() => navigate("/pods")}>
          Cancel
        </Button>
      </div>
    </form>
  );
}
