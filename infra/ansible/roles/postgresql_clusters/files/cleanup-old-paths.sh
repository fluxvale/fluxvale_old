#!/bin/bash
# Delete old backup paths from R2 buckets
# The clusters are now writing to new paths, so these are safe to delete

set -euo pipefail

STAGING_BUCKET=$(fnox get --config infra/secrets/fnox.toml R2_BUCKET_NAME)
PROD_BUCKET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_BUCKET_NAME)
STAGING_ENDPOINT=$(fnox get --config infra/secrets/fnox.toml R2_ENDPOINT)
PROD_ENDPOINT=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ENDPOINT)
STAGING_KEY=$(fnox get --config infra/secrets/fnox.toml R2_ACCESS_KEY_ID)
STAGING_SECRET=$(fnox get --config infra/secrets/fnox.toml R2_SECRET_ACCESS_KEY)
PROD_KEY=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ACCESS_KEY_ID)
PROD_SECRET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_SECRET_ACCESS_KEY)

echo "=== Deleting old staging path (fluxvale-staging-db/) ==="
AWS_ACCESS_KEY_ID=$STAGING_KEY AWS_SECRET_ACCESS_KEY=$STAGING_SECRET AWS_ENDPOINT_URL=$STAGING_ENDPOINT aws s3 rm s3://$STAGING_BUCKET/fluxvale-staging-db/ --endpoint-url $STAGING_ENDPOINT --region auto --recursive

echo ""
echo "=== Deleting old production path (fluxvale-production-db/) ==="
AWS_ACCESS_KEY_ID=$PROD_KEY AWS_SECRET_ACCESS_KEY=$PROD_SECRET AWS_ENDPOINT_URL=$PROD_ENDPOINT aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/ --endpoint-url $PROD_ENDPOINT --region auto --recursive

echo ""
echo "=== Deleting old authentik path (authentik-db/) ==="
AWS_ACCESS_KEY_ID=$PROD_KEY AWS_SECRET_ACCESS_KEY=$PROD_SECRET AWS_ENDPOINT_URL=$PROD_ENDPOINT aws s3 rm s3://$PROD_BUCKET/authentik-db/ --endpoint-url $PROD_ENDPOINT --region auto --recursive

echo ""
echo "=== Cleanup complete ==="
