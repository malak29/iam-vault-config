#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}💾 Backing up Vault data...${NC}"

BACKUP_DIR="./backups/$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP_DIR"

ROOT_TOKEN=$(cat ./secrets/root_token)

# Export secrets
echo -e "${BLUE}📤 Exporting secrets...${NC}"

# Database secrets
curl -s -H "X-Vault-Token: $ROOT_TOKEN" \
  http://localhost:8200/v1/secret/data/database | \
  jq '.data.data' > "$BACKUP_DIR/database.json"

# JWT secrets
curl -s -H "X-Vault-Token: $ROOT_TOKEN" \
  http://localhost:8200/v1/secret/data/jwt | \
  jq '.data.data' > "$BACKUP_DIR/jwt.json"

# OAuth2 secrets
curl -s -H "X-Vault-Token: $ROOT_TOKEN" \
  http://localhost:8200/v1/secret/data/oauth2 | \
  jq '.data.data' > "$BACKUP_DIR/oauth2.json"

# AWS secrets
curl -s -H "X-Vault-Token: $ROOT_TOKEN" \
  http://localhost:8200/v1/secret/data/aws | \
  jq '.data.data' > "$BACKUP_DIR/aws.json"

# Notification secrets
curl -s -H "X-Vault-Token: $ROOT_TOKEN" \
  http://localhost:8200/v1/secret/data/notifications | \
  jq '.data.data' > "$BACKUP_DIR/notifications.json"

# Copy tokens
cp -r ./secrets "$BACKUP_DIR/"

# Create restore script
cat > "$BACKUP_DIR/restore.sh" << 'EOF'
#!/bin/bash
echo "🔄 Restoring Vault secrets..."

ROOT_TOKEN=$(cat ./secrets/root_token)

# Restore database secrets
curl -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"data\":$(cat database.json)}" \
  http://localhost:8200/v1/secret/data/database

# Restore JWT secrets
curl -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"data\":$(cat jwt.json)}" \
  http://localhost:8200/v1/secret/data/jwt

# Restore OAuth2 secrets
curl -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"data\":$(cat oauth2.json)}" \
  http://localhost:8200/v1/secret/data/oauth2

# Restore AWS secrets
curl -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"data\":$(cat aws.json)}" \
  http://localhost:8200/v1/secret/data/aws

# Restore notification secrets
curl -X POST \
  -H "X-Vault-Token: $ROOT_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"data\":$(cat notifications.json)}" \
  http://localhost:8200/v1/secret/data/notifications

echo "✅ Vault secrets restored!"
EOF

chmod +x "$BACKUP_DIR/restore.sh"

echo -e "${GREEN}✅ Backup completed: $BACKUP_DIR${NC}"
echo -e "${BLUE}💡 To restore: cd $BACKUP_DIR && ./restore.sh${NC}"
