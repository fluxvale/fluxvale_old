import { useState, useEffect, useMemo, useRef } from "react";
import { useForm, Controller } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useNavigate } from "react-router-dom";
import { useQueryClient } from "@tanstack/react-query";
import type { CreatePodPayload } from "@/api/pod-types";
import type { CatalogApp } from "@/api/catalog-types";
import { useCreatePod, useDeployPod, useApps } from "@/api/hooks";
import { PodEnvVarEditor } from "./PodEnvVarEditor";
import { ConfigurableEnvVars } from "./ConfigurableEnvVars";
import { cn } from "@/lib/utils";
import { Input } from "@/components/ui/Input";
import { Button } from "@/components/ui/Button";
import { Alert } from "@/components/ui/Alert";
import { Slider } from "@/components/ui/Slider";
import { RegionPicker, type Region } from "@/components/ui/RegionPicker";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/Select";

const createPodSchema = z.object({
  name: z.string().min(1, "Name is required"),
  cpu_cores: z.number().min(0.25).max(4.0).step(0.25),
  memory_mb: z.number().int(),
  storage_gb: z.number().int().min(0),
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
const storageValues = storageOptions.map((o) => o.value);

const regions: Region[] = [
  { id: "eu", label: "Europe", tag: "EU", city: "Frankfurt", recommended: true },
  { id: "us", label: "United States", tag: "US", disabled: true },
];

const DEFAULT_REGION = "eu";

/** Snap a value to the closest entry in a sorted option list. */
function nearestOption(opts: number[], target: number): number {
  return opts.reduce((best, cur) =>
    Math.abs(cur - target) < Math.abs(best - target) ? cur : best
  );
}

interface CreatePodFormProps {
  className?: string;
  /** App id to preselect on mount (e.g. from a ?app= query param). */
  initialAppId?: string;
}

export function CreatePodForm({ className, initialAppId }: CreatePodFormProps) {
  const navigate = useNavigate();
  const createPod = useCreatePod();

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
      cpu_cores: 0.5,
      memory_mb: 256,
      storage_gb: 0,
      env_vars: {},
    },
  });

  const [hasEnvVarError, setHasEnvVarError] = useState(false);
  const [hasSchemaError, setHasSchemaError] = useState(false);
  const [region, setRegion] = useState(DEFAULT_REGION);

  // Catalog app picker (required — no custom image option)
  const { data: apps, isLoading: appsLoading, isError: isAppsError } = useApps();

  const catalogApps = useMemo(
    () => (apps ?? []).filter((app) => !!app.appVersions?.length),
    [apps]
  );

  const [selectedAppId, setSelectedAppId] = useState<string>("");
  const didInitFromUrl = useRef(false);

  const selectedAppVersionId = useMemo(() => {
    const app = catalogApps.find((a) => a.id === selectedAppId);
    return app?.appVersions?.[0]?.id;
  }, [catalogApps, selectedAppId]);

  // Schema for the selected AppVersion (empty when the version exposes no
  // configurable vars — the form then shows only the free-form editor).
  const configurableEnvVarSchema = useMemo(() => {
    const app = catalogApps.find((a) => a.id === selectedAppId);
    return app?.appVersions?.[0]?.configurable_env_vars ?? {};
  }, [catalogApps, selectedAppId]);
  const hasConfigurableSchema = Object.keys(configurableEnvVarSchema).length > 0;

  // Reset the schema-error flag when the schema section is absent — otherwise a
  // required-field error from a previously-selected schema app would leak across
  // app switches and keep submit disabled (the section unmounts without firing
  // onErrorChange(false)).
  useEffect(() => {
    if (!hasConfigurableSchema) setHasSchemaError(false);
  }, [hasConfigurableSchema]);

  function prefillFromApp(app: CatalogApp) {
    const latest = app.appVersions?.[0];
    /* istanbul ignore if -- defensive: catalogApps filters for apps with versions */
    if (!latest) return;
    const opts = { shouldValidate: true, shouldDirty: true };
    setValue("cpu_cores", Number(latest.default_cpu_cores), opts);
    setValue("memory_mb", nearestOption(memoryOptions, latest.default_memory_mb), opts);
    setValue("storage_gb", nearestOption(storageValues, latest.default_storage_gb), opts);
    // Schema field defaults are a frontend pre-fill hint (per fluxvale-1pc.2);
    // the backend separately applies default_env_vars. Schema defaults overlay.
    const schemaDefaults = Object.fromEntries(
      Object.entries(latest.configurable_env_vars ?? {})
        .filter(([, spec]) => spec.default !== undefined && spec.default !== "")
        .map(([field, spec]) => [field, spec.default as string])
    );
    /* istanbul ignore next -- defensive: default_env_vars is NOT NULL (default %{}); the ?? guards against null serialization */
    setValue("env_vars", { ...(latest.default_env_vars ?? {}), ...schemaDefaults }, opts);
  }

  // On mount: preselect app from initialAppId prop (catalog deep-link)
  useEffect(() => {
    /* istanbul ignore if -- guards against double-init in React StrictMode */
    if (didInitFromUrl.current) return;
    if (appsLoading || isAppsError || catalogApps.length === 0) return;
    didInitFromUrl.current = true;

    if (initialAppId) {
      const app = catalogApps.find((a) => a.id === initialAppId);
      if (app) {
        setSelectedAppId(app.id);
        prefillFromApp(app);
      }
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [appsLoading, isAppsError, catalogApps, initialAppId]);

  const handleAppChange = (appId: string) => {
    setSelectedAppId(appId);
    const app = catalogApps.find((a) => a.id === appId);
    if (app) prefillFromApp(app);
  };

  const queryClient = useQueryClient();
  const deployPod = useDeployPod();

  const onSubmit = async (data: CreatePodFormData) => {
    // Catalog app is required — the submit button is disabled when no app is selected.
    /* istanbul ignore if -- defensive: submit button is disabled when no app is selected */
    if (!selectedAppVersionId) return;

    // Step 1: Create the pod (saves to database)
    // Backend derives image/port from the AppVersion and resolves region→cluster.
    const payload = {
      ...data,
      app_version_id: selectedAppVersionId,
      region,
    } as CreatePodPayload;
    const newPod = await createPod.mutateAsync(payload);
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
      navigate(`/pods/${createdPodId}`);
    } catch {
      // Deployment failed - pod record is kept in database for retry/debugging
      // Navigate to pod detail where user can see error state and retry deploy
      // The pod remains in "pending" state until successfully deployed or deleted
      await queryClient.invalidateQueries({ queryKey: ["pods", createdPodId] });
      navigate(`/pods/${createdPodId}`);
      // Error state is tracked by the deployPod mutation's error state
    }
  };

  const noAppSelected = !selectedAppId;
  const submitDisabled =
    isSubmitting || createPod.isPending || hasEnvVarError || hasSchemaError || noAppSelected;
  const submitLabel =
    isSubmitting || createPod.isPending
      ? "Creating..."
      : hasEnvVarError
        ? "Fix env var errors"
        : hasSchemaError
          ? "Fill required fields"
          : noAppSelected
            ? "Select an app"
            : "Create Pod";

  return (
    <form onSubmit={handleSubmit(onSubmit)} className={cn("space-y-6", className)}>
      {/* Catalog app (required) */}
      <div className="flex flex-col gap-1.5">
        <label htmlFor="catalog-app" className="text-sm font-medium text-content">
          Application <span className="text-danger">*</span>
        </label>
        <Select
          value={selectedAppId}
          onValueChange={handleAppChange}
          disabled={appsLoading || isAppsError}
        >
          <SelectTrigger id="catalog-app" aria-label="Application" aria-required="true">
            <SelectValue
              placeholder={
                appsLoading
                  ? "Loading..."
                  : isAppsError
                    ? "Error loading catalog"
                    : "Select an application"
              }
            />
          </SelectTrigger>
          <SelectContent>
            {catalogApps.map((app) => (
              <SelectItem key={app.id} value={app.id}>
                {app.name}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <p className="text-xs text-content-muted">
          Choose an application from the catalog to deploy.
        </p>
      </div>

      {/* Name */}
      <Input
        label="Pod Name"
        placeholder="My Application"
        error={errors.name?.message}
        {...register("name")}
      />

      {/* Region */}
      <div className="flex flex-col gap-1.5">
        <span className="text-sm font-medium text-content">Region</span>
        <RegionPicker regions={regions} value={region} onChange={setRegion} />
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
      {hasConfigurableSchema ? (
        <Controller
          name="env_vars"
          control={control}
          render={({ field }) => {
            // Split env_vars into schema-driven values and free-form extras so
            // schema fields are never editable twice.
            const schemaValues: Record<string, string> = {};
            const extraValues: Record<string, string> = {};
            for (const [k, v] of Object.entries(field.value)) {
              if (configurableEnvVarSchema[k]) schemaValues[k] = v;
              else extraValues[k] = v;
            }
            const merge = (sv: Record<string, string>, ev: Record<string, string>) => ({
              ...ev,
              ...sv,
            });
            return (
              <div className="flex flex-col gap-4">
                <div className="flex flex-col gap-1.5">
                  <span className="text-sm font-medium text-content">Configuration</span>
                  <ConfigurableEnvVars
                    schema={configurableEnvVarSchema}
                    values={schemaValues}
                    onChange={(sv) => field.onChange(merge(sv, extraValues))}
                    onErrorChange={setHasSchemaError}
                  />
                </div>
                <div className="flex flex-col gap-1.5">
                  <span className="text-sm font-medium text-content">
                    Advanced environment variables
                  </span>
                  <PodEnvVarEditor
                    value={extraValues}
                    onChange={(ev) => field.onChange(merge(schemaValues, ev))}
                    onErrorChange={setHasEnvVarError}
                    error={errors.env_vars?.message?.toString()}
                    reservedKeys={Object.keys(configurableEnvVarSchema)}
                  />
                </div>
              </div>
            );
          }}
        />
      ) : (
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
      )}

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
