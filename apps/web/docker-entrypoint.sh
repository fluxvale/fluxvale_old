#!/bin/sh
set -e

CONFIG_FILE="/usr/share/nginx/html/config.js"

AUTHENTIK_BASE_URL="${AUTHENTIK_BASE_URL:-http://localhost:9000/application/o/fluxvale}"
APP_DOMAIN="${APP_DOMAIN:-fluxvale.dev}"

cat > "$CONFIG_FILE" <<EOF
window.__FLUXVALE_CONFIG__ = {
  AUTHENTIK_BASE_URL: "${AUTHENTIK_BASE_URL}",
  APP_DOMAIN: "${APP_DOMAIN}",
};
EOF

echo "Generated runtime config:"
echo "  AUTHENTIK_BASE_URL=${AUTHENTIK_BASE_URL}"
echo "  APP_DOMAIN=${APP_DOMAIN}"

exec nginx -g "daemon off;"
