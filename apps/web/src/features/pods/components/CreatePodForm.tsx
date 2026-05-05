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

const slugRegex = /^[a-z0-9][a-z0-9-]*[a-z0-9]$/;

// Docker image format: [registry/]name[:tag|@digest]
// Allows: nginx, nginx:latest, myregistry.io/user/nginx:v1.2.3, nginx@sha256:abc123
const dockerImageRegex =
  /^(?:[a-zA-Z0-9](?:[a-zA-Z0-9._-]*[a-zA-Z0-9])?\/)*[a-zA-Z0-9](?:[a-zA-Z0-9._-]*[a-zA-Z0-9])?(?::[a-zA-Z0-9._-]+|@[a-zA-Z0-9]+:[a-fA-F0-9]+)?$/;

const createPodSchema = z.object({
  name: z.string().min(1, "Name is required"),
  slug: z
    .string()
    .min(2, "Slug must be at least 2 characters")
    .regex(
      slugRegex,
      "Slug must contain only lowercase letters, numbers, and hyphens (cannot start/end with hyphen)"
    ),
  image: z
    .string()
    .min(1, "Docker image is required")
    .regex(
      dockerImageRegex,
      "Invalid Docker image format. Examples: nginx, nginx:alpine, myregistry.io/myapp:v1.0"
    ),
  port: z.number().int().min(1).max(65535),
  subdomain: z
    .string()
    .min(2, "Subdomain must be at least 2 characters")
    .regex(slugRegex, "Subdomain must contain only lowercase letters, numbers, and hyphens"),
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

function generateSlug(name: string): string {
  return name
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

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
      slug: "",
      image: "",
      port: 80,
      subdomain: "",
      cpu_cores: 0.5,
      memory_mb: 256,
      storage_gb: 0,
      cluster_id: "",
      env_vars: {},
    },
  });

  // Track which fields have been explicitly edited by user to disable auto-fill
  const [userEditedFields, setUserEditedFields] = useState<Set<string>>(new Set());
  const [hasEnvVarError, setHasEnvVarError] = useState(false);

  // Extract register return to preserve react-hook-form's onChange for touched state tracking
  const nameField = register("name");

  // Auto-generate slug and subdomain from name
  const handleNameChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const newName = e.target.value;
    const newSlug = generateSlug(newName);

    // Call register's onChange first to preserve react-hook-form's touched state tracking
    void nameField.onChange(e);

    // Only auto-fill if user hasn't explicitly edited these fields
    if (!userEditedFields.has("slug")) {
      setValue("slug", newSlug, { shouldValidate: true });
    }
    if (!userEditedFields.has("subdomain")) {
      setValue("subdomain", newSlug, { shouldValidate: true });
    }
  };

  const queryClient = useQueryClient();
  const deployPod = useDeployPod();

  const onSubmit = async (data: CreatePodFormData) => {
    try {
      // Step 1: Create the pod (saves to database)
      const newPod = await createPod.mutateAsync(data as CreatePodPayload);

      // Step 2: Deploy to Kubernetes (creates actual K8s resources)
      if (newPod?.data?.id) {
        await deployPod.mutateAsync(newPod.data.id);
      }

      // Step 3: Wait for cache invalidation before navigating
      await queryClient.invalidateQueries({ queryKey: ["pods"] });
      navigate("/pods");
    } catch {
      // Error is handled by the mutation's error state
    }
  };

  return (
    <form onSubmit={handleSubmit(onSubmit)} className={cn("space-y-6", className)}>
      {/* Name */}
      <div>
        <label htmlFor="name" className="block text-sm font-medium text-gray-700 mb-1">
          Pod Name
        </label>
        <input
          type="text"
          id="name"
          {...nameField}
          onChange={handleNameChange}
          className={cn(
            "w-full px-3 py-2 border rounded-md",
            errors.name
              ? "border-red-500 focus:border-red-500 focus:ring-red-500"
              : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
          )}
          placeholder="My Application"
        />
        {errors.name && <p className="mt-1 text-sm text-red-600">{errors.name.message}</p>}
      </div>

      {/* Slug */}
      <div>
        <label htmlFor="slug" className="block text-sm font-medium text-gray-700 mb-1">
          Slug
        </label>
        <input
          type="text"
          id="slug"
          {...register("slug")}
          onBlur={() => setUserEditedFields((prev) => new Set(prev).add("slug"))}
          className={cn(
            "w-full px-3 py-2 border rounded-md",
            errors.slug
              ? "border-red-500 focus:border-red-500 focus:ring-red-500"
              : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
          )}
          placeholder="my-application"
        />
        <p className="mt-1 text-xs text-gray-500">
          Used for internal identification. Lowercase letters, numbers, and hyphens only.
        </p>
        {errors.slug && <p className="mt-1 text-sm text-red-600">{errors.slug.message}</p>}
      </div>

      {/* Image */}
      <div>
        <label htmlFor="image" className="block text-sm font-medium text-gray-700 mb-1">
          Docker Image
        </label>
        <input
          type="text"
          id="image"
          {...register("image")}
          className={cn(
            "w-full px-3 py-2 border rounded-md",
            errors.image
              ? "border-red-500 focus:border-red-500 focus:ring-red-500"
              : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
          )}
          placeholder="nginx:alpine"
        />
        {errors.image && <p className="mt-1 text-sm text-red-600">{errors.image.message}</p>}
      </div>

      {/* Port */}
      <div>
        <label htmlFor="port" className="block text-sm font-medium text-gray-700 mb-1">
          Container Port
        </label>
        <input
          type="number"
          id="port"
          {...register("port", { valueAsNumber: true })}
          min={1}
          max={65535}
          className={cn(
            "w-full px-3 py-2 border rounded-md",
            errors.port
              ? "border-red-500 focus:border-red-500 focus:ring-red-500"
              : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
          )}
        />
        {errors.port && <p className="mt-1 text-sm text-red-600">{errors.port.message}</p>}
      </div>

      {/* Subdomain */}
      <div>
        <label htmlFor="subdomain" className="block text-sm font-medium text-gray-700 mb-1">
          Subdomain
        </label>
        <div className="flex">
          <input
            type="text"
            id="subdomain"
            {...register("subdomain")}
            onBlur={() => setUserEditedFields((prev) => new Set(prev).add("subdomain"))}
            className={cn(
              "flex-1 px-3 py-2 border border-r-0 rounded-l-md",
              errors.subdomain
                ? "border-red-500 focus:border-red-500 focus:ring-red-500"
                : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
            )}
            placeholder="my-app"
          />
          <span className="px-3 py-2 bg-gray-100 border border-gray-300 rounded-r-md text-gray-600 text-sm">
            .fluxvale.dev
          </span>
        </div>
        {errors.subdomain && (
          <p className="mt-1 text-sm text-red-600">{errors.subdomain.message}</p>
        )}
      </div>

      {/* Cluster */}
      <div>
        <label htmlFor="cluster_id" className="block text-sm font-medium text-gray-700 mb-1">
          Cluster
        </label>
        <select
          id="cluster_id"
          {...register("cluster_id")}
          disabled={clustersLoading || !!clustersError}
          className={cn(
            "w-full px-3 py-2 border rounded-md",
            errors.cluster_id || clustersError
              ? "border-red-500 focus:border-red-500 focus:ring-red-500"
              : "border-gray-300 focus:border-blue-500 focus:ring-blue-500",
            (clustersLoading || clustersError) && "bg-gray-100"
          )}
        >
          <option value="">
            {clustersLoading
              ? "Loading..."
              : clustersError
                ? "Error loading clusters"
                : "Select a cluster"}
          </option>
          {clusters?.map((cluster: ClusterAttributes) => (
            <option key={cluster.id} value={cluster.id}>
              {cluster.name} ({cluster.region})
            </option>
          ))}
        </select>
        {clustersError && (
          <div className="mt-2 p-3 bg-red-50 border border-red-200 rounded-md">
            <p className="text-sm text-red-700">
              Failed to load clusters. Please check your connection and try again.
            </p>
          </div>
        )}
        {errors.cluster_id && (
          <p className="mt-1 text-sm text-red-600">{errors.cluster_id.message}</p>
        )}
      </div>

      {/* Resources */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        {/* CPU */}
        <div>
          <label htmlFor="cpu_cores" className="block text-sm font-medium text-gray-700 mb-1">
            CPU Cores
          </label>
          <input
            type="number"
            id="cpu_cores"
            step={0.25}
            min={0.25}
            max={4}
            {...register("cpu_cores", { valueAsNumber: true })}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:border-blue-500 focus:ring-blue-500"
          />
          <input
            type="range"
            min={0.25}
            max={4}
            step={0.25}
            value={watch("cpu_cores")}
            onChange={(e) => setValue("cpu_cores", parseFloat(e.target.value))}
            className="w-full mt-2"
          />
        </div>

        {/* Memory */}
        <div>
          <label htmlFor="memory_mb" className="block text-sm font-medium text-gray-700 mb-1">
            Memory (MB)
          </label>
          <select
            id="memory_mb"
            {...register("memory_mb", { valueAsNumber: true })}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:border-blue-500 focus:ring-blue-500"
          >
            {memoryOptions.map((opt) => (
              <option key={opt} value={opt}>
                {opt} MB
              </option>
            ))}
          </select>
        </div>

        {/* Storage */}
        <div>
          <label htmlFor="storage_gb" className="block text-sm font-medium text-gray-700 mb-1">
            Storage
          </label>
          <select
            id="storage_gb"
            {...register("storage_gb", { valueAsNumber: true })}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:border-blue-500 focus:ring-blue-500"
          >
            {storageOptions.map((opt) => (
              <option key={opt.value} value={opt.value}>
                {opt.label}
              </option>
            ))}
          </select>
          <p className="mt-1 text-xs text-gray-500">Persistent storage for your application data</p>
        </div>
      </div>

      {/* Environment Variables */}
      <div>
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Environment Variables
        </label>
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
      {createPod.isError && (
        <div className="p-3 bg-red-50 border border-red-200 rounded-md">
          <p className="text-sm text-red-600">
            {createPod.error instanceof Error
              ? createPod.error.message
              : "Failed to create pod. Please try again."}
          </p>
        </div>
      )}

      {/* Submit */}
      <div className="flex items-center gap-4">
        <button
          type="submit"
          disabled={isSubmitting || createPod.isPending || hasEnvVarError}
          className="px-6 py-2 bg-indigo-600 text-white font-medium rounded-md hover:bg-indigo-700 disabled:bg-indigo-300 disabled:cursor-not-allowed transition-colors"
        >
          {isSubmitting || createPod.isPending
            ? "Creating..."
            : hasEnvVarError
              ? "Fix duplicate env vars"
              : "Create Pod"}
        </button>
        <button
          type="button"
          onClick={() => navigate("/pods")}
          className="px-6 py-2 bg-gray-200 text-gray-700 font-medium rounded-md hover:bg-gray-300 transition-colors"
        >
          Cancel
        </button>
      </div>
    </form>
  );
}
