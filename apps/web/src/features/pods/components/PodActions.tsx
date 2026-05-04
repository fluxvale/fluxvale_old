import { useState } from "react";
import type { PodWithRelationships, PodStatus } from "@/api/pod-types";
import { useDeployPod, useStopPod, useStartPod, useDeletePod, useDestroyK8s } from "@/api/hooks";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";

type ActionType = "deploy" | "start" | "stop" | "destroyK8s" | "delete";

interface PodActionsProps {
  pod: PodWithRelationships;
  size?: "sm" | "md";
  onAction?: (action: ActionType) => void;
}

type ActionConfig = {
  label: string;
  variant: "primary" | "secondary" | "danger";
  requiresConfirm: boolean;
  confirmTitle?: string;
  confirmMessage?: string;
};

const actionConfigs: Record<ActionType, ActionConfig> = {
  deploy: {
    label: "Deploy",
    variant: "primary",
    requiresConfirm: false,
  },
  stop: {
    label: "Stop",
    variant: "secondary",
    requiresConfirm: true,
    confirmTitle: "Stop Pod",
    confirmMessage:
      "Are you sure you want to stop this pod? It will be unavailable until started again.",
  },
  start: {
    label: "Start",
    variant: "primary",
    requiresConfirm: false,
  },
  destroyK8s: {
    label: "Destroy K8s",
    variant: "danger",
    requiresConfirm: true,
    confirmTitle: "Destroy Kubernetes Resources",
    confirmMessage:
      "This will tear down all Kubernetes resources for this pod. The pod data will be preserved but you'll need to redeploy.",
  },
  delete: {
    label: "Delete",
    variant: "danger",
    requiresConfirm: true,
    confirmTitle: "Delete Pod",
    confirmMessage: "Are you sure you want to delete this pod? This action cannot be undone.",
  },
};

function getAvailableActions(status: PodStatus): ActionType[] {
  switch (status) {
    case "pending":
      return ["deploy", "delete"];
    case "deploying":
      return []; // No actions while deploying
    case "running":
      return ["stop", "delete"];
    case "stopped":
      return ["start", "delete"];
    case "error":
      return ["deploy", "destroyK8s", "delete"];
    default:
      return [];
  }
}

export function PodActions({ pod, size = "md", onAction }: PodActionsProps) {
  const [pendingAction, setPendingAction] = useState<ActionType | null>(null);

  const deployMutation = useDeployPod();
  const stopMutation = useStopPod();
  const startMutation = useStartPod();
  const deleteMutation = useDeletePod();
  const destroyK8sMutation = useDestroyK8s();

  const mutations: Record<
    ActionType,
    { isPending: boolean; mutateAsync: (id: string) => Promise<unknown>; error: Error | null }
  > = {
    deploy: deployMutation,
    stop: stopMutation,
    start: startMutation,
    destroyK8s: destroyK8sMutation,
    delete: deleteMutation,
  };

  const [actionError, setActionError] = useState<string | null>(null);

  const availableActions = getAvailableActions(pod.status);
  const buttonSizeClasses = size === "sm" ? "px-2 py-1 text-sm" : "px-4 py-2 text-base";

  const handleAction = (action: ActionType) => {
    setActionError(null);
    const config = actionConfigs[action];
    if (config.requiresConfirm) {
      setPendingAction(action);
    } else {
      executeAction(action);
    }
  };

  const executeAction = async (action: ActionType) => {
    const mutation = mutations[action];
    if (!mutation) return;

    try {
      await mutation.mutateAsync(pod.id);
      setActionError(null);
      onAction?.(action);
      setPendingAction(null);
    } catch (err) {
      const message = err instanceof Error ? err.message : "An unexpected error occurred";
      setActionError(message);
      // Don't dismiss the dialog on error so user sees the error message
    }
  };

  const pendingConfig = pendingAction ? actionConfigs[pendingAction] : null;

  return (
    <>
      <div className="flex items-center gap-2">
        {availableActions.map((action) => {
          const config = actionConfigs[action];
          const mutation = mutations[action];
          const isLoading = mutation?.isPending;

          const variantClasses = {
            primary: "bg-indigo-600 text-white hover:bg-indigo-700 disabled:bg-indigo-300",
            secondary: "bg-gray-200 text-gray-700 hover:bg-gray-300 disabled:bg-gray-100",
            danger: "bg-red-600 text-white hover:bg-red-700 disabled:bg-red-300",
          };

          return (
            <button
              key={action}
              onClick={() => handleAction(action)}
              disabled={isLoading}
              className={`${buttonSizeClasses} rounded-md font-medium transition-colors ${variantClasses[config.variant]}`}
            >
              {isLoading ? "..." : config.label}
            </button>
          );
        })}
      </div>

      {pendingConfig && (
        <ConfirmDialog
          isOpen={!!pendingAction}
          title={pendingConfig.confirmTitle!}
          message={pendingConfig.confirmMessage!}
          confirmLabel={actionConfigs[pendingAction].label}
          confirmVariant={actionConfigs[pendingAction].variant}
          onConfirm={() => executeAction(pendingAction!)}
          onCancel={() => {
            setPendingAction(null);
            setActionError(null);
          }}
          isLoading={mutations[pendingAction]?.isPending}
          error={actionError}
        />
      )}
    </>
  );
}
