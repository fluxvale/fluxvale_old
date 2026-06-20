#!/usr/bin/env bash
# Source this to load ALL tofu environment variables for the authentik opentofu dir.
# Usage:  source infra/secrets/load-tf-env-authentik.sh
# Then:   cd infra/opentofu/authentik && tofu plan
#
# Requires: BWS_ACCESS_TOKEN in env, fnox + bws installed (mise install).
set -euo pipefail

SD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="$SD/fnox.toml"

# fnox needs the config path explicitly when not run from infra/secrets/.
fnx() { fnox -c "$CFG" "$@"; }

export AWS_ACCESS_KEY_ID="$(fnx -P infrastructure get TF_STATE_R2_ACCESS_KEY_ID)"
export AWS_SECRET_ACCESS_KEY="$(fnx -P infrastructure get TF_STATE_R2_SECRET_ACCESS_KEY)"
export AWS_REGION=auto
export TF_VAR_authentik_token="$(fnx -P infrastructure get AUTHENTIK_TOKEN)"
export TF_VAR_postmark_api_key_staging="$(fnx get POSTMARK_API_KEY)"
export TF_VAR_postmark_sender_email_staging="$(fnx get POSTMARK_SENDER_EMAIL)"
export TF_VAR_postmark_api_key_production="$(fnx -P production get POSTMARK_API_KEY)"
export TF_VAR_postmark_sender_email_production="$(fnx -P production get POSTMARK_SENDER_EMAIL)"

echo "✓ All tofu env for authentik loaded (AWS + TF_VAR_*)"
