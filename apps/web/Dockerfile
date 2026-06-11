# Multi-stage Dockerfile for FluxVale React frontend
# Build context: apps/web/

# ------------------------------------------------------------------------------
# Builder stage
# ------------------------------------------------------------------------------
FROM node:24-alpine AS builder

WORKDIR /app

# Copy package files first for optimal Docker layer caching
COPY package.json package-lock.json ./
RUN npm ci

# Copy application source and build
COPY . .
ARG VITE_AUTHENTIK_BASE_URL=http://localhost:9000
RUN VITE_AUTHENTIK_BASE_URL="${VITE_AUTHENTIK_BASE_URL}" npm run build

# ------------------------------------------------------------------------------
# Runtime stage
# ------------------------------------------------------------------------------
FROM nginx:1.27-alpine AS app

# Copy custom nginx config for SPA routing
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Copy built assets from builder stage
COPY --from=builder /app/dist /usr/share/nginx/html

# Run as non-root user for security (numeric UID/GID for Kubernetes compatibility)
RUN chown -R 101:101 /usr/share/nginx/html /var/cache/nginx /var/log/nginx /etc/nginx/conf.d && \
    touch /var/run/nginx.pid && \
    chown -R 101:101 /var/run/nginx.pid
USER 101:101

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --quiet --tries=1 --spider http://localhost/ || exit 1

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
