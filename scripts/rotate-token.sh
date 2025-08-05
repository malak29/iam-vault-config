#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🔄 Rotating IAM service tokens...${NC}"

ROOT_TOKEN=$(cat ./secrets/root_token)

# Function to rotate a service token
rotate_service_token() {
    local service_name=$1
    local old_token_file="./secrets/${service_name}-service-token"
    local backup_file="./secrets/${service_name}-service-token.backup"
    
    echo -e "${BLUE}🔄 Rotating token for $service_name service...${NC}"
    
    # Backup old token
    if [ -f "$old_token_file" ]; then
        cp "$old_token_file" "$backup_file"
        echo -e "${YELLOW}📄 Old token backed up${NC}"
    fi
    
    # Create new token
    local new_token=$(curl -s -X POST \
      -H "X-Vault-Token: $ROOT_TOKEN" \
      -H "Content-Type: application/json" \
      -d "{
        \"policies\": [\"iam-services\"],
        \"ttl\": \"768h\",
        \"renewable\": true,
        \"display_name\": \"iam-${service_name}-service-rotated\"
      }" \
      http://localhost:8200/v1/auth/token/create | jq -r '.auth.client_token')
    
    if [ "$new_token" != "null" ] && [ -n "$new_token" ]; then
        echo $new_token > "$old_token_file"
        echo -e "${GREEN}✅ New token created for $service_name${NC}"
        
        # Revoke old token if backup exists
        if [ -f "$backup_file" ]; then
            local old_token=$(cat "$backup_file")
            curl -s -X POST \
              -H "X-Vault-Token: $ROOT_TOKEN" \
              -d "{\"token\":\"$old_token\"}" \
              http://localhost:8200/v1/auth/token/revoke > /dev/null
            echo -e "${YELLOW}🗑️  Old token revoked${NC}"
            rm "$backup_file"
        fi
    else
        echo -e "${RED}❌ Failed to create new token for $service_name${NC}"
        # Restore backup if new token creation failed
        if [ -f "$backup_file" ]; then
            mv "$backup_file" "$old_token_file"
        fi
        return 1
    fi
}

# Rotate tokens for all services
for service in user auth authorization notification gateway; do
    rotate_service_token $service
done

echo -e "${GREEN}🎉 All tokens rotated successfully!${NC}"
echo -e "${YELLOW}⚠️  Remember to restart services to use new tokens${NC}"
