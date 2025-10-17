#!/bin/bash

# Blockchain Infrastructure Management System - Setup Script
# Professional setup for GitHub repository

echo "🚀 Blockchain Infrastructure Management System"
echo "=============================================="
echo ""

# Check if git is installed
if ! command -v git &> /dev/null; then
    echo "❌ Git is not installed. Please install Git first."
    exit 1
fi

echo "✅ Git is available"

# Initialize git repository if not already initialized
if [ ! -d ".git" ]; then
    echo "📁 Initializing Git repository..."
    git init
    echo "✅ Git repository initialized"
else
    echo "📁 Git repository already exists"
fi

echo ""
echo "📋 Setting up repository..."

# Add all files
echo "Adding files to git..."
git add .

# Create initial commit
echo "Creating initial commit..."
git commit -m "🚀 Initial commit: Blockchain Infrastructure Management System

✨ Features:
- Multi-blockchain support (Bitcoin, Ethereum, Solana)
- Multi-cloud deployment (AWS, GCP, Azure, OpenStack)
- Infrastructure as Code (Terraform + Ansible)
- Kubernetes orchestration with Helm
- Comprehensive monitoring (OpenTelemetry + Prometheus + Grafana)
- Security-first approach (Vault + KMS)
- CI/CD pipelines with GitHub Actions
- Production-ready architecture

🛠️ Tech Stack:
- Python 3.11 + FastAPI
- Terraform + Ansible
- Kubernetes + Helm
- OpenTelemetry + Prometheus + Grafana
- HashiCorp Vault + Cloud KMS
- PostgreSQL + Redis
- GitHub Actions

Perfect for DevOps engineers and blockchain infrastructure roles! 🎯"

echo ""
echo "✅ Initial commit created!"
echo ""

echo "🌐 Next steps:"
echo "1. Create a new repository on GitHub"
echo "2. Run the following commands:"
echo ""
echo "   git branch -M main"
echo "   git remote add origin https://github.com/YOUR_USERNAME/blockchain-node-infrastructure.git"
echo "   git push -u origin main"
echo ""

echo "📊 Your repository includes:"
echo "   ✅ Professional README with badges"
echo "   ✅ Complete project structure"
echo "   ✅ CI/CD workflows"
echo "   ✅ Multi-cloud Terraform modules"
echo "   ✅ Kubernetes manifests"
echo "   ✅ Monitoring stack"
echo "   ✅ Test suites"
echo ""

echo "🚀 Ready to showcase your DevOps skills!"