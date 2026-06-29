#!/bin/sh
set -e

CONFIG_FILE="/usr/share/nginx/html/config.js"

AUTHENTIK_BASE_URL="${AUTHENTIK_BASE_URL:-http://localhost:9000/application/o/fluxvale}"
APP_DOMAIN="${APP_DOMAIN:-fluxvale.dev}"
AUTH_MODE="${AUTH_MODE:-}"

cat > "$CONFIG_FILE" <<EOF
window.__FLUXVALE_CONFIG__ = {
  AUTHENTIK_BASE_URL: "${AUTHENTIK_BASE_URL}",
  APP_DOMAIN: "${APP_DOMAIN}",
  AUTH_MODE: "${AUTH_MODE}",
};
EOF

echo "Generated runtime config:"
echo "  AUTHENTIK_BASE_URL=${AUTHENTIK_BASE_URL}"
echo "  APP_DOMAIN=${APP_DOMAIN}"
echo "  AUTH_MODE=${AUTH_MODE}"

exec nginx -g "daemon off;"
