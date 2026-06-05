#!/bin/bash
# Aggressive cleanup - keep only last 2 days for all environments
# since we're starting fresh with daily backups

export AWS_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ACCESS_KEY_ID)
export AWS_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml --profile production R2_SECRET_ACCESS_KEY)
export AWS_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ENDPOINT)
PROD_BUCKET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_BUCKET_NAME)

# Keep only last 2 days
CUTOFF=$(date -d '2 days ago' +%Y-%m-%d)

echo "=== Production Cleanup (keep only >= $CUTOFF) ==="
for prefix in $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$CUTOFF" ]]; then
        echo "  Deleting production: $prefix"
        aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
    fi
done

echo ""
echo "=== Authentik Cleanup (keep only >= $CUTOFF) ==="
for prefix in $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}'); do
    date_str=$(echo $prefix | sed 's/T.*//' | sed 's/\(....\)\(..\)\(..\)/\1-\2-\3/')
    if [[ "$date_str" < "$CUTOFF" ]]; then
        echo "  Deleting authentik: $prefix"
        aws s3 rm s3://$PROD_BUCKET/authentik-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
    fi
done

echo ""
echo "Remaining base backups:"
echo "  Production: $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | wc -l)"
echo "  Authentik: $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | wc -l)"
