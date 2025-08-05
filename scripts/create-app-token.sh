#!/bin/bash

# ===============================================================
# Create Application Tokens for IAM Services
# ===============================================================

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔐 Creating application tokens for IAM services...${NC}"

# Check if Vault is running
if ! curl -s http://localhost:8200/v1/sys/health > /dev/null; then
    echo -e "${RED}❌ Vault is not running on localhost:8200${NC}"
    echo -e "${YELLOW}💡 Run 'docker-compose up vault' first${NC}"
    exit 1
fi

# Check if root token exists
if [ ! -f "./secrets/root_token" ]; then
    echo -e "${RED}❌ Root token not found. Run init-vault.sh first${NC}"
    exit 1
fi

ROOT_TOKEN=$(cat ./secrets/root_token)
echo -e "${GREEN}✅ Found root token${NC}"

# Create directories
mkdir -p ./secrets
mkdir -p ./env

# Create policy for IAM services
echo -e "${BLUE}📝 Creating IAM services policy...${NC}"
curl -s -X PUT \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  --data-binary @policies/iam-policy.hcl \
  http://localhost:8200/v1/sys/policies/acl/iam-services

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Policy created successfully${NC}"
else
    echo -e "${RED}❌ Failed to create policy${NC}"
    exit 1
fi

# Function to create service token
create_service_token() {
    local service_name=$1
    local display_name=$2
    
    echo -e "${BLUE}🔑 Creating token for $service_name...${NC}"
    
    local token_response=$(curl -s -X POST \
      -H "X-Vault-Token: $ROOT_TOKEN" \
      -H "Content-Type: application/json" \
      -d "{
        \"policies\": [\"iam-services\"],
        \"ttl\": \"768h\",
        \"renewable\": true,
        \"display_name\": \"$display_name\",
        \"meta\": {
          \"service\": \"$service_name\",
          \"environment\": \"development\"
        }
      }" \
      http://localhost:8200/v1/auth/token/create)
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}❌ Failed to create token for $service_name${NC}"
        return 1
    fi
    
    local token=$(echo $token_response | jq -r '.auth.client_token')
    
    if [ "$token" == "null" ] || [ -z "$token" ]; then
        echo -e "${RED}❌ Invalid token response for $service_name${NC}"
        echo "Response: $token_response"
        return 1
    fi
    
    echo $token > "./secrets/${service_name}-service-token"
    echo -e "${GREEN}✅ Token created for $service_name${NC}"
    return 0
}

# Create tokens for each service
create_service_token "user" "iam-user-service"
create_service_token "auth" "iam-auth-service"
create_service_token "authorization" "iam-authorization-service"
create_service_token "notification" "iam-notification-service"
create_service_token "gateway" "iam-api-gateway"

# Verify all tokens were created
echo -e "${BLUE}🔍 Verifying created tokens...${NC}"

for service in user auth authorization notification gateway; do
    if [ -f "./secrets/${service}-service-token" ]; then
        token=$(cat "./secrets/${service}-service-token")
        
        # Test token validity
        response=$(curl -s -H "X-Vault-Token: $token" http://localhost:8200/v1/auth/token/lookup-self)
        if echo $response | jq -e '.data' > /dev/null; then
            echo -e "${GREEN}✅ $service service token is valid${NC}"
        else
            echo -e "${RED}❌ $service service token is invalid${NC}"
        fi
    else
        echo -e "${RED}❌ $service service token file not found${NC}"
    fi
done

# Generate environment files for each service
echo -e "${BLUE}📁 Generating environment files...${NC}"

# User Service Environment
cat > ./env/user-service.env << EOF
# User Service Vault Configuration
VAULT_ENABLED=true
VAULT_HOST=localhost
VAULT_PORT=8200
VAULT_TOKEN=$(cat ./secrets/user-service-token)
VAULT_SCHEME=http

# Service Configuration
SPRING_PROFILES_ACTIVE=prod
EOF

# Auth Service Environment
cat > ./env/auth-service.env << EOF
# Auth Service Vault Configuration
VAULT_ENABLED=true
VAULT_HOST=localhost
VAULT_PORT=8200
VAULT_TOKEN=$(cat ./secrets/auth-service-token)
VAULT_SCHEME=http

# Service Configuration
SPRING_PROFILES_ACTIVE=prod
OAUTH2_SUCCESS_URL=http://localhost:3000/auth/callback
OAUTH2_FAILURE_URL=http://localhost:3000/login?error=oauth2_failed
OAUTH2_REDIRECT_URI=http://localhost:8082
EOF

# Authorization Service Environment
cat > ./env/authorization-service.env << EOF
# Authorization Service Vault Configuration
VAULT_ENABLED=true
VAULT_HOST=localhost
VAULT_PORT=8200
VAULT_TOKEN=$(cat ./secrets/authorization-service-token)
VAULT_SCHEME=http

# Service Configuration
SPRING_PROFILES_ACTIVE=prod
EOF

# Notification Service Environment
cat > ./env/notification-service.env << EOF
# Notification Service Vault Configuration
VAULT_ENABLED=true
VAULT_HOST=localhost
VAULT_PORT=8200
VAULT_TOKEN=$(cat ./secrets/notification-service-token)
VAULT_SCHEME=http

# Service Configuration
SPRING_PROFILES_ACTIVE=prod
EMAIL_PROVIDER=smtp
SMS_PROVIDER=mock
AWS_ENABLED=false
EOF

# API Gateway Environment
cat > ./env/gateway.env << EOF
# API Gateway Vault Configuration
VAULT_ENABLED=true
VAULT_HOST=localhost
VAULT_PORT=8200
VAULT_TOKEN=$(cat ./secrets/gateway-token)
VAULT_SCHEME=http

# Service Configuration
SPRING_PROFILES_ACTIVE=prod
USER_SERVICE_URL=http://localhost:8081
AUTH_SERVICE_URL=http://localhost:8082
AUTHORIZATION_SERVICE_URL=http://localhost:8083
NOTIFICATION_SERVICE_URL=http://localhost:8084
EOF

# Generate Docker Compose override for Vault tokens
cat > ./docker-compose.vault.yml << EOF
# Docker Compose override with Vault tokens
version: '3.8'

services:
  user-service:
    environment:
      VAULT_ENABLED: true
      VAULT_TOKEN: $(cat ./secrets/user-service-token)

  auth-service:
    environment:
      VAULT_ENABLED: true
      VAULT_TOKEN: $(cat ./secrets/auth-service-token)

  authorization-service:
    environment:
      VAULT_ENABLED: true
      VAULT_TOKEN: $(cat ./secrets/authorization-service-token)

  notification-service:
    environment:
      VAULT_ENABLED: true
      VAULT_TOKEN: $(cat ./secrets/notification-service-token)

  api-gateway:
    environment:
      VAULT_ENABLED: true
      VAULT_TOKEN: $(cat ./secrets/gateway-token)
EOF

echo -e "${GREEN}✅ Environment files created in ./env/${NC}"
echo -e "${GREEN}✅ Docker Compose override created: ./docker-compose.vault.yml${NC}"

# Display token information
echo -e "\n${BLUE}📋 Token Summary:${NC}"
echo -e "${YELLOW}┌─────────────────────────────────────────┐${NC}"
echo -e "${YELLOW}│ Service Tokens Created                  │${NC}"
echo -e "${YELLOW}├─────────────────────────────────────────┤${NC}"

for service in user auth authorization notification gateway; do
    if [ -f "./secrets/${service}-service-token" ]; then
        token_length=$(wc -c < "./secrets/${service}-service-token")
        echo -e "${YELLOW}│${NC} ${service^} Service: ${GREEN}✅ Created${NC} (${token_length} chars)${YELLOW}${NC}"
    else
        echo -e "${YELLOW}│${NC} ${service^} Service: ${RED}❌ Failed${NC}${YELLOW}${NC}"
    fi
done

echo -e "${YELLOW}└─────────────────────────────────────────┘${NC}"

# Usage instructions
echo -e "\n${BLUE}📖 Usage Instructions:${NC}"
echo -e "${GREEN}For individual service development:${NC}"
echo -e "  source ./env/user-service.env && cd ../iam-user-service && ./gradlew bootRun"
echo -e "  source ./env/auth-service.env && cd ../iam-auth-service && ./gradlew bootRun"

echo -e "\n${GREEN}For Docker deployment with Vault:${NC}"
echo -e "  export VAULT_ENABLED=true"
echo -e "  docker-compose -f docker-compose.yml -f docker-compose.vault.yml up"

echo -e "\n${GREEN}For Docker deployment without Vault:${NC}"
echo -e "  export VAULT_ENABLED=false"
echo -e "  docker-compose up"

echo -e "\n${BLUE}🔒 Security Notes:${NC}"
echo -e "${YELLOW}⚠️  Keep ./secrets/ directory secure and never commit to version control${NC}"
echo -e "${YELLOW}⚠️  Rotate tokens regularly in production${NC}"
echo -e "${YELLOW}⚠️  Use Vault Agent or Kubernetes secrets in production${NC}"

echo -e "\n${GREEN}🎉 Vault tokens created successfully!${NC}"