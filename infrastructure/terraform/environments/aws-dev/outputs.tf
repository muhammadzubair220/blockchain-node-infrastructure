# Outputs for AWS Development Environment

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.blockchain_infrastructure.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = module.blockchain_infrastructure.vpc_cidr
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.blockchain_infrastructure.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.blockchain_infrastructure.private_subnet_ids
}

output "eks_cluster_id" {
  description = "EKS cluster ID"
  value       = module.blockchain_infrastructure.eks_cluster_id
}

output "eks_cluster_arn" {
  description = "EKS cluster ARN"
  value       = module.blockchain_infrastructure.eks_cluster_arn
}

output "eks_cluster_endpoint" {
  description = "Endpoint for EKS control plane"
  value       = module.blockchain_infrastructure.eks_cluster_endpoint
}

output "eks_cluster_security_group_id" {
  description = "Security group ids attached to the cluster control plane"
  value       = module.blockchain_infrastructure.eks_cluster_security_group_id
}

output "eks_node_group_arn" {
  description = "Amazon Resource Name (ARN) of the EKS Node Group"
  value       = module.blockchain_infrastructure.eks_node_group_arn
}

output "s3_backup_bucket" {
  description = "Name of the S3 bucket for backups"
  value       = module.blockchain_infrastructure.s3_backup_bucket
}

output "kms_key_id" {
  description = "The globally unique identifier for the key"
  value       = module.blockchain_infrastructure.kms_key_id
}

# Connection information
output "kubectl_config_command" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.blockchain_infrastructure.eks_cluster_id}"
}

output "grafana_url" {
  description = "URL to access Grafana (after deployment)"
  value       = "http://grafana.${var.project_name}.local"
}

output "prometheus_url" {
  description = "URL to access Prometheus (after deployment)"
  value       = "http://prometheus.${var.project_name}.local"
}