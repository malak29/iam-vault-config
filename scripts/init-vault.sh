#!/bin/bash

echo "🔐 Initializing HashiCorp Vault for IAM System..."

# Wait for Vault to be ready
until curl -s http://localhost:8200/v1/sys/health > /dev/null; do
  echo "Waiting for Vault to be ready..."
  sleep 2
done

# Initialize Vault
echo "Initializing Vault..."
INIT_RESPONSE=$(curl -s -X POST -d '{"secret_shares":5,"secret_threshold":3}' http://localhost:8200/v1/sys/init)

# Extract keys and root token
UNSEAL_KEY_1=$(echo $INIT_RESPONSE | jq -r '.keys[0]')
UNSEAL_KEY_2=$(echo $INIT_RESPONSE | jq -r '.keys[1]') 
UNSEAL_KEY_3=$(echo $INIT_RESPONSE | jq -r '.keys[2]')
ROOT_TOKEN=$(echo $INIT_RESPONSE | jq -r '.root_token')

# Save keys securely
mkdir -p ./secrets
echo $UNSEAL_KEY_1 > ./secrets/unseal_key_1
echo $UNSEAL_KEY_2 > ./secrets/unseal_key_2
echo $UNSEAL_KEY_3 > ./secrets/unseal_key_3
echo $ROOT_TOKEN > ./secrets/root_token

# Unseal Vault
echo "Unsealing Vault..."
curl -s -X POST -d "{\"key\":\"$UNSEAL_KEY_1\"}" http://localhost:8200/v1/sys/unseal
curl -s -X POST -d "{\"key\":\"$UNSEAL_KEY_2\"}" http://localhost:8200/v1/sys/unseal
curl -s -X POST -d "{\"key\":\"$UNSEAL_KEY_3\"}" http://localhost:8200/v1/sys/unseal

# Enable KV secrets engine
echo "Enabling KV secrets engine..."
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{"type":"kv-v2"}' \
  http://localhost:8200/v1/sys/mounts/secret

# Create IAM secrets
echo "Creating IAM secrets..."

# Database secrets
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{
    "data": {
      "host": "localhost",
      "port": "5432",
      "database": "iam_db",
      "username": "iam_malak", 
      "password": "Malak123",
      "url": "r2dbc:postgresql://localhost:5432/iam_db"
    }
  }' \
  http://localhost:8200/v1/secret/data/database

# JWT secrets
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{
    "data": {
      "secret": "production-jwt-secret-key-256-bits-minimum",
      "expiration-ms": "3600000",
      "refresh-expiration-ms": "604800000"
    }
  }' \
  http://localhost:8200/v1/secret/data/jwt

# OAuth2 secrets
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{
    "data": {
      "google-client-id": "your-google-client-id",
      "google-client-secret": "your-google-client-secret",
      "github-client-id": "your-github-client-id", 
      "github-client-secret": "your-github-client-secret",
      "facebook-client-id": "your-facebook-client-id",
      "facebook-client-secret": "your-facebook-client-secret"
    }
  }' \
  http://localhost:8200/v1/secret/data/oauth2

# AWS secrets
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{
    "data": {
      "access-key-id": "your-aws-access-key",
      "secret-access-key": "your-aws-secret-key",
      "region": "us-east-1",
      "s3-bucket": "iam-notification-templates"
    }
  }' \
  http://localhost:8200/v1/secret/data/aws

# Email/SMS secrets
curl -s -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -d '{
    "data": {
      "smtp-username": "your-email@gmail.com",
      "smtp-password": "your-app-password",
      "sendgrid-api-key": "your-sendgrid-api-key",
      "twilio-account-sid": "your-twilio-account-sid",
      "twilio-auth-token": "your-twilio-auth-token"
    }
  }' \
  http://localhost:8200/v1/secret/data/notifications

echo "✅ Vault initialized and secrets created!"
echo "🔑 Root token saved to ./secrets/root_token"
echo "🗝️ Unseal keys saved to ./secrets/unseal_key_*"
