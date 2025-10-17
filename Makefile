# Blockchain Node Infrastructure Management System
# Professional Makefile for development and deployment

.PHONY: help dev-setup build test deploy clean

# Default target
help: ## Show this help message
	@echo "Blockchain Node Infrastructure Management System"
	@echo "================================================"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# Development Environment
dev-setup: ## Set up local development environment
	@echo "🚀 Setting up development environment..."
	docker-compose -f docker-compose.dev.yml up -d
	@echo "✅ Development environment ready!"
	@echo "   - API Gateway: http://localhost:8000"
	@echo "   - Grafana: http://localhost:3000"
	@echo "   - Prometheus: http://localhost:9090"

dev-down: ## Stop development environment
	docker-compose -f docker-compose.dev.yml down

# Build and Test
build: ## Build all Docker images
	@echo "🔨 Building Docker images..."
	docker-compose build
	@echo "✅ Build complete!"

test: ## Run all tests
	@echo "🧪 Running tests..."
	python -m pytest tests/ -v --cov=src/
	@echo "✅ Tests complete!"

test-integration: ## Run integration tests
	@echo "🔗 Running integration tests..."
	python -m pytest tests/integration/ -v
	@echo "✅ Integration tests complete!"

lint: ## Run code linting
	@echo "🔍 Running linters..."
	black src/ tests/
	flake8 src/ tests/
	mypy src/
	@echo "✅ Linting complete!"

# Infrastructure Management
terraform-init: ## Initialize Terraform
	@echo "🏗️ Initializing Terraform..."
	cd infrastructure/terraform && terraform init
	@echo "✅ Terraform initialized!"

terraform-plan: ## Plan Terraform deployment
	@echo "📋 Planning Terraform deployment..."
	cd infrastructure/terraform && terraform plan
	@echo "✅ Terraform plan complete!"

terraform-apply: ## Apply Terraform configuration
	@echo "🚀 Applying Terraform configuration..."
	cd infrastructure/terraform && terraform apply -auto-approve
	@echo "✅ Infrastructure deployed!"

terraform-destroy: ## Destroy Terraform infrastructure
	@echo "💥 Destroying infrastructure..."
	cd infrastructure/terraform && terraform destroy -auto-approve
	@echo "✅ Infrastructure destroyed!"

# Kubernetes Deployment
k8s-deploy: ## Deploy to Kubernetes
	@echo "☸️ Deploying to Kubernetes..."
	kubectl apply -k k8s/overlays/development/
	@echo "✅ Kubernetes deployment complete!"

k8s-status: ## Check Kubernetes deployment status
	@echo "📊 Checking Kubernetes status..."
	kubectl get pods,services,ingress -n blockchain-infra

helm-install: ## Install Helm charts
	@echo "⚓ Installing Helm charts..."
	helm upgrade --install blockchain-infra k8s/helm-charts/blockchain-infra/
	@echo "✅ Helm installation complete!"

# Node Management
deploy-bitcoin-node: ## Deploy Bitcoin node
	@echo "₿ Deploying Bitcoin node..."
	curl -X POST http://localhost:8000/api/v1/nodes \
		-H "Content-Type: application/json" \
		-d '{"network": "bitcoin", "node_type": "full_node", "cloud_provider": "aws", "region": "us-west-2"}'
	@echo "✅ Bitcoin node deployment initiated!"

deploy-ethereum-node: ## Deploy Ethereum node
	@echo "⟠ Deploying Ethereum node..."
	curl -X POST http://localhost:8000/api/v1/nodes \
		-H "Content-Type: application/json" \
		-d '{"network": "ethereum", "node_type": "full_node", "cloud_provider": "aws", "region": "us-west-2"}'
	@echo "✅ Ethereum node deployment initiated!"

deploy-solana-node: ## Deploy Solana node
	@echo "◎ Deploying Solana node..."
	curl -X POST http://localhost:8000/api/v1/nodes \
		-H "Content-Type: application/json" \
		-d '{"network": "solana", "node_type": "validator", "cloud_provider": "aws", "region": "us-west-2"}'
	@echo "✅ Solana node deployment initiated!"

# Monitoring and Health Checks
health-check: ## Run health checks
	@echo "🏥 Running health checks..."
	curl -f http://localhost:8000/health || exit 1
	curl -f http://localhost:9090/-/healthy || exit 1
	curl -f http://localhost:3000/api/health || exit 1
	@echo "✅ All services healthy!"

logs: ## View application logs
	@echo "📋 Viewing logs..."
	docker-compose logs -f api-gateway node-orchestrator

metrics: ## View metrics
	@echo "📊 Opening metrics dashboard..."
	open http://localhost:3000/d/blockchain-overview

# Security
security-scan: ## Run security scans
	@echo "🔒 Running security scans..."
	docker run --rm -v $(PWD):/app securecodewarrior/docker-security-scan /app
	@echo "✅ Security scan complete!"

vault-setup: ## Set up HashiCorp Vault
	@echo "🔐 Setting up Vault..."
	docker run --name vault -d -p 8200:8200 vault:latest
	@echo "✅ Vault setup complete!"

# Production Deployment
deploy-production: ## Deploy to production
	@echo "🚀 Deploying to production..."
	@$(MAKE) terraform-apply
	@$(MAKE) k8s-deploy
	@$(MAKE) health-check
	@echo "✅ Production deployment complete!"

# Cleanup
clean: ## Clean up development environment
	@echo "🧹 Cleaning up..."
	docker-compose down -v
	docker system prune -f
	@echo "✅ Cleanup complete!"

# Documentation
docs: ## Generate documentation
	@echo "📚 Generating documentation..."
	mkdocs build
	@echo "✅ Documentation generated!"

docs-serve: ## Serve documentation locally
	@echo "📖 Serving documentation..."
	mkdocs serve

# Database Management
db-migrate: ## Run database migrations
	@echo "🗄️ Running database migrations..."
	python -m alembic upgrade head
	@echo "✅ Database migrations complete!"

db-seed: ## Seed database with sample data
	@echo "🌱 Seeding database..."
	python scripts/seed_database.py
	@echo "✅ Database seeded!"

# Backup and Recovery
backup: ## Create system backup
	@echo "💾 Creating backup..."
	python scripts/backup_system.py
	@echo "✅ Backup complete!"

restore: ## Restore from backup
	@echo "🔄 Restoring from backup..."
	python scripts/restore_system.py
	@echo "✅ Restore complete!"

# Performance Testing
load-test: ## Run load tests
	@echo "⚡ Running load tests..."
	k6 run tests/performance/load-test.js
	@echo "✅ Load tests complete!"

# Version Management
version: ## Show current version
	@echo "📋 Current version:"
	@cat VERSION

release: ## Create new release
	@echo "🏷️ Creating new release..."
	python scripts/create_release.py
	@echo "✅ Release created!"