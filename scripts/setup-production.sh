#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🏭 Setting up Vault for Production...${NC}"

if [ -z "$VAULT_ADDR" ]; then
    echo -e "${RED}❌ VAULT_ADDR environment variable not set${NC}"
    echo -e "${YELLOW}💡 Example: export VAULT_ADDR=https://vault.yourcompany.com${NC}"
    exit 1
fi

if [ -z "$VAULT_TOKEN" ]; then
    echo -e "${RED}❌ VAULT_TOKEN environment variable not set${NC}"
    echo -e "${YELLOW}💡 Use your production Vault root token${NC}"
    exit 1
fi

echo -e "${BLUE}🔐 Configuring production secrets...${NC}"

# Create production secrets
vault kv put secret/database \
  host="$DB_HOST" \
  port="$DB_PORT" \
  database="$DB_NAME" \
  username="$DB_USERNAME" \
  password="$DB_PASSWORD" \
  url="r2dbc:postgresql://$DB_HOST:$DB_PORT/$DB_NAME"

vault kv put secret/jwt \
  secret="$JWT_SECRET" \
  expiration-ms="3600000" \
  refresh-expiration-ms="604800000"

vault kv put secret/oauth2 \
  google-client-id="$GOOGLE_CLIENT_ID" \
  google-client-secret="$GOOGLE_CLIENT_SECRET" \
  github-client-id="$GITHUB_CLIENT_ID" \
  github-client-secret="$GITHUB_CLIENT_SECRET"

vault kv put secret/aws \
  access-key-id="$AWS_ACCESS_KEY_ID" \
  secret-access-key="$AWS_SECRET_ACCESS_KEY" \
  region="$AWS_REGION" \
  s3-bucket="$AWS_S3_BUCKET"

vault kv put secret/notifications \
  sendgrid-api-key="$SENDGRID_API_KEY" \
  twilio-account-sid="$TWILIO_ACCOUNT_SID" \
  twilio-auth-token="$TWILIO_AUTH_TOKEN"

echo -e "${GREEN}✅ Production secrets configured!${NC}"
