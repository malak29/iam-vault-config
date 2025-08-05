#!/bin/bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🔍 Checking Vault health and service tokens...${NC}"

# Check Vault health
vault_health=$(curl -s http://localhost:8200/v1/sys/health)
vault_status=$(echo $vault_health | jq -r '.sealed')

if [ "$vault_status" == "false" ]; then
    echo -e "${GREEN}✅ Vault is unsealed and healthy${NC}"
else
    echo -e "${RED}❌ Vault is sealed or unhealthy${NC}"
    exit 1
fi

# Check each service token
echo -e "\n${BLUE}🔑 Checking service tokens:${NC}"

for service in user auth authorization notification gateway; do
    token_file="./secrets/${service}-service-token"
    
    if [ -f "$token_file" ]; then
        token=$(cat "$token_file")
        
        # Check token validity
        response=$(curl -s -H "X-Vault-Token: $token" http://localhost:8200/v1/auth/token/lookup-self)
        
        if echo $response | jq -e '.data' > /dev/null; then
            ttl=$(echo $response | jq -r '.data.ttl')
            renewable=$(echo $response | jq -r '.data.renewable')
            
            echo -e "${GREEN}✅ $service service token: Valid (TTL: ${ttl}s, Renewable: $renewable)${NC}"
            
            # Warn if TTL is low
            if [ "$ttl" -lt 86400 ]; then  # Less than 24 hours
                echo -e "${YELLOW}⚠️  Token expires soon - consider renewal${NC}"
            fi
        else
            echo -e "${RED}❌ $service service token: Invalid or expired${NC}"
        fi
    else
        echo -e "${RED}❌ $service service token: File not found${NC}"
    fi
done

# Check secrets accessibility
echo -e "\n${BLUE}🗂️  Checking secrets accessibility:${NC}"

secrets=("database" "jwt" "oauth2" "aws" "notifications")

for secret in "${secrets[@]}"; do
    # Use first available token to test
    test_token=$(cat ./secrets/user-service-token 2>/dev/null || echo "")
    
    if [ -n "$test_token" ]; then
        response=$(curl -s -H "X-Vault-Token: $test_token" http://localhost:8200/v1/secret/data/$secret)
        
        if echo $response | jq -e '.data.data' > /dev/null; then
            echo -e "${GREEN}✅ $secret secrets: Accessible${NC}"
        else
            echo -e "${RED}❌ $secret secrets: Not accessible${NC}"
        fi
    fi
done

echo -e "\n${GREEN}🎉 Health check completed!${NC}"
