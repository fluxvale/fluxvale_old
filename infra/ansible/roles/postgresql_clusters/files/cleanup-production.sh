#!/bin/bash
# Cleanup production and authentik buckets

export AWS_ACCESS_KEY_ID=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ACCESS_KEY_ID)
export AWS_SECRET_ACCESS_KEY=$(fnox get --config infra/secrets/fnox.toml --profile production R2_SECRET_ACCESS_KEY)
export AWS_ENDPOINT_URL=$(fnox get --config infra/secrets/fnox.toml --profile production R2_ENDPOINT)
PROD_BUCKET=$(fnox get --config infra/secrets/fnox.toml --profile production R2_BUCKET_NAME)

# Production cleanup
for prefix in $(aws s3 ls s3://$PROD_BUCKET/fluxvale-production-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}' | grep -E '202605(2[2-8]|29)'); do
    echo "Deleting production: $prefix"
    aws s3 rm s3://$PROD_BUCKET/fluxvale-production-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
done

# Authentik cleanup
for prefix in $(aws s3 ls s3://$PROD_BUCKET/authentik-db/base/ --endpoint-url $AWS_ENDPOINT_URL --region auto | awk '{print $2}' | grep -E '202605(2[2-8]|29)'); do
    echo "Deleting authentik: $prefix"
    aws s3 rm s3://$PROD_BUCKET/authentik-db/base/$prefix --endpoint-url $AWS_ENDPOINT_URL --region auto --recursive
done

echo "Production cleanup complete!"
