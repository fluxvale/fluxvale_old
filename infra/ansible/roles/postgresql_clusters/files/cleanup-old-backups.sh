#!/bin/bash
# Cleanup script for old hourly backups in R2
# Deletes base backups older than 7 days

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

# Calculate cutoff date (7 days ago)
CUTOFF_DATE=$(date -d '7 days ago' +%Y-%m-%d)

echo "Cleaning up backups older than $CUTOFF_DATE"

# Staging bucket cleanup
echo "Cleaning staging bucket..."
for prefix in $(aws s3 ls s3://$STAGING_BUCKET/fluxvale-staging-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}'); do
    # Extract date from prefix (e.g., 20260522T060300 -> 2026-05-22)
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$CUTOFF_DATE" ]]; then
        echo "Deleting old staging base backup: $prefix"
        AWS_ACCESS_KEY_ID=$AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY=$AWS_SECRET_ACCESS_KEY AWS_ENDPOINT_URL=$AWS_ENDPOINT_URL aws s3 rm s3://$STAGING_BUCKET/fluxvale-staging-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
    fi
done

# Production bucket cleanup
echo "Cleaning production bucket..."
for prefix in $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$CUTOFF_DATE" ]]; then
        echo "Deleting old production base backup: $prefix"
        AWS_ACCESS_KEY_ID=$PROD_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY=$PROD_SECRET_ACCESS_KEY AWS_ENDPOINT_URL=$PROD_ENDPOINT_URL aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
    fi
done

# Authentik cleanup
echo "Cleaning authentik backups..."
for prefix in $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$CUTOFF_DATE" ]]; then
        echo "Deleting old authentik base backup: $prefix"
        AWS_ACCESS_KEY_ID=$PROD_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY=$PROD_SECRET_ACCESS_KEY AWS_ENDPOINT_URL=$PROD_ENDPOINT_URL aws s3 rm s3://$PROD_BUCKET/authentik-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
    fi
done

echo "Cleanup complete!"
