.PHONY: help init start stop status backup restore rotate clean

help: ## Show this help message
	@echo "IAM Vault Configuration Management"
	@echo "=================================="
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z_-]+:.*##/ { printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

init: ## Initialize Vault with IAM secrets
	@./scripts/init-vault.sh
	@./scripts/create-app-tokens.sh

start: ## Start Vault container
	@docker-compose up -d vault
	@echo "🔐 Vault started on http://localhost:8200"

stop: ## Stop Vault container
	@docker-compose down vault

status: ## Check Vault and token status
	@./scripts/health-check.sh

backup: ## Backup Vault secrets
	@./scripts/backup-vault.sh

rotate: ## Rotate service tokens
	@./scripts/rotate-tokens.sh

clean: ## Clean up secrets and data
	@echo "⚠️  This will delete ALL secrets and tokens!"
	@read -p "Are you sure? (y/N): " confirm && [ "$$confirm" = "y" ]
	@rm -rf ./secrets ./data ./env
	@docker-compose down -v
	@echo "🧹 Cleaned up Vault data"

setup-prod: ## Setup production Vault (requires env vars)
	@./scripts/setup-production.sh