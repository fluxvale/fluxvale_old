#!/bin/bash
# Complete cleanup of all old base backups in R2
# Staging: keep only last 1 day
# Production + Authentik: keep only last 7 days

set -euo pipefail

# Staging credentials
export AWS_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml R2_ACCESS_KEY_ID)
export AWS_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml R2_SECRET_ACCESS_KEY)
export AWS_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml R2_ENDPOINT)
STAGING_BUCKET=$(fnox get --config infra/secrets/fnox.toml R2_BUCKET_NAME)

# Production credentials
export PROD_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ACCESS_KEY_ID)
export PROD_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml --profile production R2_SECRET_ACCESS_KEY)
export PROD_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ENDPOINT)
PROD_BUCKET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_BUCKET_NAME)

# Calculate cutoff dates
STAGING_CUTOFF=$(date -d '1 day ago' +%Y-%m-%d)
PROD_CUTOFF=$(date -d '7 days ago' +%Y-%m-%d)

echo "=== Staging Cleanup (keep only >= $STAGING_CUTOFF) ==="
for prefix in $(aws s3 ls s3://$STAGING_BUCKET/fluxvale-staging-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$STAGING_CUTOFF" ]]; then
        echo "  Deleting staging: $prefix"
        aws s3 rm s3://$STAGING_BUCKET/fluxvale-staging-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
    fi
done

echo ""
echo "=== Production Cleanup (keep only >= $PROD_CUTOFF) ==="
for prefix in $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$PROD_CUTOFF" ]]; then
        echo "  Deleting production: $prefix"
        aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
    fi
done

echo ""
echo "=== Authentik Cleanup (keep only >= $PROD_CUTOFF) ==="
for prefix in $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$PROD_CUTOFF" ]]; then
        echo "  Deleting authentik: $prefix"
        aws s3 rm s3://$PROD_BUCKET/authentik-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
    fi
done

echo ""
echo "=== Cleanup Complete ==="

echo ""
echo "Remaining base backups:"
echo "  Staging: $(aws s3 ls s3://$STAGING_BUCKET/fluxvale-staging-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | wc -l)"
echo "  Production: $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | wc -l)"
echo "  Authentik: $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | wc -l)"
