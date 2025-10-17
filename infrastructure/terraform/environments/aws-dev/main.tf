# AWS Development Environment
# Professional Terraform configuration for blockchain infrastructure

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state backend (uncomment and configure for production)
  # backend "s3" {
  #   bucket = "your-terraform-state-bucket"
  #   key    = "blockchain-infra/dev/terraform.tfstate"
  #   region = "us-west-2"
  # }
}

# Configure AWS Provider
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "blockchain-infrastructure"
      Environment = "development"
      ManagedBy   = "terraform"
      Owner       = "devops-team"
    }
  }
}

# Use our AWS module
module "blockchain_infrastructure" {
  source = "../../modules/aws"

  # Project configuration
  project_name = var.project_name
  environment  = var.environment
  region       = var.aws_region

  # Network configuration
  vpc_cidr               = var.vpc_cidr
  public_subnet_cidrs    = var.public_subnet_cidrs
  private_subnet_cidrs   = var.private_subnet_cidrs
  allowed_ssh_cidrs      = var.allowed_ssh_cidrs
  allowed_k8s_cidrs      = var.allowed_k8s_cidrs

  # EKS configuration
  kubernetes_version     = var.kubernetes_version
  node_capacity_type     = var.node_capacity_type
  node_instance_types    = var.node_instance_types
  node_desired_size      = var.node_desired_size
  node_min_size          = var.node_min_size
  node_max_size          = var.node_max_size

  # Common tags
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
    Owner       = "devops-team"
    CostCenter  = "infrastructure"
  }
}