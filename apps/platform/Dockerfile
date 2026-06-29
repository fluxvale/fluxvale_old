# Multi-stage Dockerfile for FluxVale Phoenix backend
# Build context: apps/platform/

# ------------------------------------------------------------------------------
# Builder stage
# ------------------------------------------------------------------------------
FROM elixir:1.19.5-otp-27 AS builder

# Install build dependencies (native compilation, git for GitHub deps)
RUN apt-get update -y && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    git \
    libssl-dev \
    make \
    pkg-config \
    && apt-get clean && rm -f /var/lib/apt/lists/*_*

WORKDIR /app

# Install Hex and Rebar (dependency managers)
RUN mix local.hex --force && mix local.rebar --force

# Copy mix files first for optimal Docker layer caching
COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

# Copy application source
COPY . .

# Compile production release
# 1. Compile Elixir code
# 2. Build and digest static assets (Tailwind + esbuild + phx.digest)
# 3. Assemble Mix release
ENV MIX_ENV=prod
# ENABLE_DEV_ROUTES compiles dev-only routes (dev-login, LiveDashboard) into the
# prod release. Used by CI compose stacks (fluxvale-64o.9) to enable dev-login
# without Authentik. Defaults to false — production builds are unaffected.
ARG ENABLE_DEV_ROUTES=false
RUN mix compile
RUN mix assets.deploy
RUN mix release

# ------------------------------------------------------------------------------
# Runtime stage
# ------------------------------------------------------------------------------
FROM debian:bookworm-slim AS app

# Install runtime dependencies only
RUN apt-get update -y && apt-get install -y --no-install-recommends \
    ca-certificates \
    libstdc++6 \
    locales \
    openssl \
    && apt-get clean && rm -f /var/lib/apt/lists/*_* \
    && sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR /app

# Copy compiled release from builder stage
COPY --from=builder /app/_build/prod/rel/flux_vale ./

# Run as non-root user for security (numeric UID/GID for Kubernetes compatibility)
RUN groupadd -r -g 1000 fluxvale && \
    useradd -r -u 1000 -g 1000 fluxvale && \
    chown -R 1000:1000 /app
USER 1000:1000

# Production runtime settings
ENV MIX_ENV=prod
ENV PHX_SERVER=true

EXPOSE 4000

ENTRYPOINT ["bin/server"]
