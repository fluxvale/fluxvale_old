#!/bin/bash
# Efficient cleanup of old backups

export AWS_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml R2_ACCESS_KEY_ID)
export AWS_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml R2_SECRET_ACCESS_KEY)
export AWS_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml R2_ENDPOINT)
STAGING_BUCKET=$(fnox get --config infra/secrets/fnox.toml R2_BUCKET_NAME)

export PROD_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ACCESS_KEY_ID)
export PROD_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml --profile production R2_SECRET_ACCESS_KEY)
export PROD_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ENDPOINT)
PROD_BUCKET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_BUCKET_NAME)

# Staging cleanup
for prefix in $(aws s3 ls s3://$STAGING_BUCKET/fluxvale-staging-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}' | grep -E '202605(2[2-8]|29)'); do
    echo "Deleting staging: $prefix"
    aws s3 rm s3://$STAGING_BUCKET/fluxvale-staging-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
done

# Production cleanup
for prefix in $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}' | grep -E '202605(2[2-8]|29)'); do
    echo "Deleting production: $prefix"
    aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
done

# Authentik cleanup
for prefix in $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $PROD_ENDPOINT_URL --region auto | awk '{print $2}' | grep -E '202605(2[2-8]|29)'); do
    echo "Deleting authentik: $prefix"
    aws s3 rm s3://$PROD_BUCKET/authentik-db/base/$prefix --endpoint-url $PROD_ENDPOINT_URL --region auto --recursive
done

echo "Cleanup complete!"
