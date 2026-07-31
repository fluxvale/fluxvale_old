import { useState } from "react";
import type { PodWithRelationships, PodStatus } from "@/api/pod-types";
import { usePodActionsContext, type ActionType } from "../PodActionsContext";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { Button } from "@/components/ui/Button";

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
    case "starting":
      return []; // No actions while starting (waiting for readiness)
    case "running":
      return ["stop", "delete"];
    case "stopped":
      return ["start", "delete"];
    case "error":
      return ["deploy", "destroyK8s", "delete"];
    case "deleting":
      return []; // No actions while deleting (async K8s teardown in progress)
    default:
      return [];
  }
}

export function PodActions({ pod, size = "md", onAction }: PodActionsProps) {
  const [pendingAction, setPendingAction] = useState<ActionType | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);

  const { mutations } = usePodActionsContext();

  const availableActions = getAvailableActions(pod.status);

  // Track which non-confirm action has an error to display inline
  const [inlineErrorAction, setInlineErrorAction] = useState<ActionType | null>(null);

  const handleAction = (action: ActionType) => {
    setActionError(null);
    setInlineErrorAction(null);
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
      setInlineErrorAction(null);
      onAction?.(action);
      setPendingAction(null);
    } catch (err) {
      const message = err instanceof Error ? err.message : "An unexpected error occurred";
      setActionError(message);
      // For non-confirm actions, show error inline
      if (!actionConfigs[action].requiresConfirm) {
        setInlineErrorAction(action);
      }
      // Don't dismiss the dialog on error so user sees the error message
    }
  };

  const pendingConfig = pendingAction ? actionConfigs[pendingAction] : null;

  // Show message when pod is deploying/starting/deleting (no actions available mid-transition)
  // Note: pending pods have deploy/delete actions, so they don't show this message
  const isTransitioning =
    (pod.status === "deploying" || pod.status === "starting" || pod.status === "deleting") &&
    availableActions.length === 0;
  const transitionMessage =
    pod.status === "starting"
      ? "Waiting for pod to become ready..."
      : pod.status === "deleting"
        ? "Deleting..."
        : "Deployment in progress...";

  return (
    <>
      <div className="flex items-center gap-2 flex-wrap">
        {isTransitioning ? (
          <span className="text-sm text-content-muted italic">{transitionMessage}</span>
        ) : (
          availableActions.map((action) => {
            const config = actionConfigs[action];
            const mutation = mutations[action];
            // Only show loading for this specific pod
            // isAnyPodPending is true when ANY pod has this action in progress
            const isLoading = mutation?.isAnyPodPending && mutation?.loadingPodId === pod.id;
            // Show inline error for this specific action
            const showInlineError = inlineErrorAction === action && actionError;

            return (
              <div key={action} className="flex flex-col gap-1">
                <Button
                  onClick={() => handleAction(action)}
                  isLoading={isLoading}
                  loadingText="..."
                  variant={config.variant}
                  size={size}
                >
                  {config.label}
                </Button>
                {showInlineError && (
                  <span className="text-xs text-danger max-w-[150px]">{actionError}</span>
                )}
              </div>
            );
          })
        )}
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
          isLoading={
            mutations[pendingAction]?.isAnyPodPending &&
            mutations[pendingAction]?.loadingPodId === pod.id
          }
          error={actionError}
        />
      )}
    </>
  );
}
