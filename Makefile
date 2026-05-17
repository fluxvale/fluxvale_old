# FluxVale Monorepo - Development Makefile
# Provides convenient shortcuts for common development tasks

.PHONY: help install setup-agent-skills dev dev-platform dev-web test test-platform test-web ci ci-platform ci-web lint format generate-types clean dev-cluster destroy-cluster

# Default target - show help
help:
	@echo "FluxVale Monorepo - Development Commands"
	@echo "=========================================="
	@echo ""
	@echo "Setup:"
	@echo "  make install             Install dependencies in both apps"
	@echo "  make setup-agent-skills  Symlink agent skills for Claude Code"
	@echo ""
	@echo "Development:"
	@echo "  make dev             Start both platform and web dev servers"
	@echo "  make dev-platform    Start Phoenix dev server (port 4000)"
	@echo "  make dev-web         Start React dev server (port 3000)"
	@echo ""
	@echo "Testing:"
	@echo "  make test            Run all tests"
	@echo "  make test-platform   Run platform tests only"
	@echo "  make test-web        Run web tests only"
	@echo "  make test-coverage   Run all tests with coverage"
	@echo ""
	@echo "CI/Quality:"
	@echo "  make ci              Run full CI checks for both apps"
	@echo "  make ci-platform     Run platform CI checks"
	@echo "  make ci-web          Run web CI checks"
	@echo "  make lint            Run linting for both apps"
	@echo "  make format          Format code in both apps"
	@echo ""
	@echo "Type Generation:"
	@echo "  make generate-types  Generate TypeScript types from OpenAPI"
	@echo ""
	@echo "Maintenance:"
	@echo "  make clean           Clean build artifacts and deps"
	@echo "  make clean-platform  Clean platform build artifacts"
	@echo "  make clean-web       Clean web build artifacts"
	@echo ""
	@echo "Infrastructure:"
	@echo "  make dev-cluster     Create local kind cluster with Traefik"
	@echo "  make destroy-cluster Destroy local kind cluster"

# ============================================================================
# Setup
# ============================================================================

install:
	@echo "Installing platform dependencies..."
	cd apps/platform && mix deps.get
	@echo "Installing web dependencies..."
	cd apps/web && npm install

setup-agent-skills:
	@echo "Setting up agent skills..."
	@mkdir -p ~/.claude/skills
	@if [ -L ~/.claude/skills/quality-gate ]; then \
		echo "quality-gate skill already linked"; \
	else \
		ln -s $(CURDIR)/.agents/skills/quality-gate ~/.claude/skills/quality-gate; \
		echo "Linked quality-gate skill to ~/.claude/skills/quality-gate"; \
	fi

# ============================================================================
# Development
# ============================================================================

dev:
	@echo "Starting both dev servers..."
	@echo "Platform will be available at http://localhost:4000"
	@echo "Web will be available at http://localhost:3000"
	@make -j2 dev-platform dev-web

dev-platform:
	cd apps/platform && mix phx.server

dev-web:
	cd apps/web && npm run dev

# ============================================================================
# Testing
# ============================================================================

test:
	@make test-platform
	@make test-web

test-platform:
	@echo "Running platform tests..."
	cd apps/platform && mix test

test-web:
	@echo "Running web tests..."
	cd apps/web && npm run test:run

test-coverage:
	@echo "Running platform tests with coverage..."
	cd apps/platform && mix coveralls.json
	@echo "Running web tests with coverage..."
	cd apps/web && npm run test:coverage

# ============================================================================
# CI / Quality Checks
# ============================================================================

ci:
	@make ci-platform
	@make ci-web

ci-platform:
	@echo "Running platform CI..."
	cd apps/platform && mix lint.ci && mix test

ci-web:
	@echo "Running web CI..."
	cd apps/web && npm run ci

lint:
	@echo "Linting platform..."
	cd apps/platform && mix lint.ci
	@echo "Linting web..."
	cd apps/web && npm run lint

format:
	@echo "Formatting platform..."
	cd apps/platform && mix format
	@echo "Formatting web..."
	cd apps/web && npm run format

# ============================================================================
# Type Generation
# ============================================================================

generate-types:
	@echo "Generating TypeScript types from OpenAPI..."
	@echo "Note: Platform must be running on port 4000"
	cd apps/web && npm run generate-types

# ============================================================================
# Cleaning
# ============================================================================

clean: clean-platform clean-web

clean-platform:
	@echo "Cleaning platform build artifacts..."
	cd apps/platform && rm -rf _build deps

clean-web:
	@echo "Cleaning web build artifacts..."
	cd apps/web && rm -rf node_modules dist coverage

# ============================================================================
# Infrastructure
# ============================================================================

LOCAL_CLUSTER_DIR := infra/opentofu/local
KUBECONFIG_FILE   := .kube/fluxvale-dev-kubeconfig.yaml

dev-cluster:
	@echo "=== FluxVale Dev Cluster Setup ==="
	@echo ""
	@echo "--- Creating kind cluster ---"
	tofu -chdir=$(LOCAL_CLUSTER_DIR) init
	tofu -chdir=$(LOCAL_CLUSTER_DIR) apply -auto-approve
	@echo ""
	@echo "--- Writing kubeconfig ---"
	@mkdir -p .kube
	tofu -chdir=$(LOCAL_CLUSTER_DIR) output -raw kubeconfig > $(KUBECONFIG_FILE)
	@echo "Kubeconfig written to $(KUBECONFIG_FILE)"
	@echo ""
	@echo "--- Waiting for nodes ---"
	KUBECONFIG=$(KUBECONFIG_FILE) kubectl wait --for=condition=Ready nodes --all --timeout=120s
	@echo ""
	@echo "--- Installing Traefik ---"
	KUBECONFIG=$(KUBECONFIG_FILE) helm repo add traefik https://traefik.github.io/charts
	KUBECONFIG=$(KUBECONFIG_FILE) helm repo update
	KUBECONFIG=$(KUBECONFIG_FILE) helm upgrade --install traefik traefik/traefik \
		--namespace traefik --create-namespace \
		-f $(CURDIR)/infra/helm/traefik/values-kind.yaml
	@echo ""
	@echo "=== Setup Complete ==="
	@echo ""
	@echo "Cluster status:"
	KUBECONFIG=$(KUBECONFIG_FILE) kubectl get nodes
	@echo ""
	@echo "Platform services:"
	KUBECONFIG=$(KUBECONFIG_FILE) kubectl get pods -A
	@echo ""
	@echo "Next steps:"
	@echo "  export KUBECONFIG=$(KUBECONFIG_FILE)"
	@echo "  kubectl get pods -A"
	@echo ""
	@echo "To tear down: make destroy-cluster"

destroy-cluster:
	@echo "=== Destroying FluxVale Dev Cluster ==="
	tofu -chdir=$(LOCAL_CLUSTER_DIR) destroy -auto-approve
	@echo ""
	@echo "Cleaning up kubeconfig file..."
	@rm -f $(KUBECONFIG_FILE)
	@echo ""
	@echo "Cluster destroyed. To recreate: make dev-cluster"
