# GCP Module Outputs

output "project_id" {
  description = "GCP project ID"
  value       = var.project_id
}

output "region" {
  description = "GCP region"
  value       = var.region
}

output "network_name" {
  description = "Name of the VPC network"
  value       = google_compute_network.blockchain_vpc.name
}

output "public_subnet_name" {
  description = "Name of the public subnet"
  value       = google_compute_subnetwork.public_subnet.name
}

output "private_subnet_name" {
  description = "Name of the private subnet"
  value       = google_compute_subnetwork.private_subnet.name
}

output "gke_cluster_name" {
  description = "Name of the GKE cluster"
  value       = google_container_cluster.blockchain_cluster.name
}

output "gke_cluster_endpoint" {
  description = "Endpoint for GKE cluster"
  value       = google_container_cluster.blockchain_cluster.endpoint
  sensitive   = true
}

output "gke_cluster_ca_certificate" {
  description = "Cluster ca certificate (base64 encoded)"
  value       = google_container_cluster.blockchain_cluster.master_auth[0].cluster_ca_certificate
  sensitive   = true
}

output "storage_bucket_name" {
  description = "Name of the storage bucket"
  value       = google_storage_bucket.blockchain_backups.name
}

output "kms_keyring_name" {
  description = "Name of the KMS key ring"
  value       = google_kms_key_ring.blockchain_keyring.name
}

output "kubectl_config_command" {
  description = "Command to configure kubectl"
  value       = "gcloud container clusters get-credentials ${google_container_cluster.blockchain_cluster.name} --region ${var.region} --project ${var.project_id}"
}