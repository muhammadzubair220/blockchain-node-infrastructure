# GCP Infrastructure Module for Blockchain Nodes
# Professional Terraform module with best practices

terraform {
  required_version = ">= 1.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 5.0"
    }
  }
}

# Data sources
data "google_compute_zones" "available" {
  region = var.region
}

# VPC Network
resource "google_compute_network" "blockchain_vpc" {
  name                    = "${var.project_name}-vpc"
  auto_create_subnetworks = false
  routing_mode           = "REGIONAL"
}

# Public Subnet
resource "google_compute_subnetwork" "public_subnet" {
  name          = "${var.project_name}-public-subnet"
  ip_cidr_range = var.public_subnet_cidr
  region        = var.region
  network       = google_compute_network.blockchain_vpc.id

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = var.pods_cidr
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = var.services_cidr
  }
}

# Private Subnet
resource "google_compute_subnetwork" "private_subnet" {
  name                     = "${var.project_name}-private-subnet"
  ip_cidr_range           = var.private_subnet_cidr
  region                  = var.region
  network                 = google_compute_network.blockchain_vpc.id
  private_ip_google_access = true
}

# Cloud Router
resource "google_compute_router" "blockchain_router" {
  name    = "${var.project_name}-router"
  region  = var.region
  network = google_compute_network.blockchain_vpc.id
}

# NAT Gateway
resource "google_compute_router_nat" "blockchain_nat" {
  name                               = "${var.project_name}-nat"
  router                            = google_compute_router.blockchain_router.name
  region                            = var.region
  nat_ip_allocate_option            = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# Firewall Rules
resource "google_compute_firewall" "blockchain_nodes" {
  name    = "${var.project_name}-nodes-fw"
  network = google_compute_network.blockchain_vpc.name

  allow {
    protocol = "tcp"
    ports    = ["8333", "8332", "30303", "8545", "8546", "8000-8020"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["blockchain-node"]
}

resource "google_compute_firewall" "ssh_access" {
  name    = "${var.project_name}-ssh-fw"
  network = google_compute_network.blockchain_vpc.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = var.allowed_ssh_cidrs
  target_tags   = ["ssh-access"]
}

resource "google_compute_firewall" "internal_communication" {
  name    = "${var.project_name}-internal-fw"
  network = google_compute_network.blockchain_vpc.name

  allow {
    protocol = "tcp"
  }

  allow {
    protocol = "udp"
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = [var.public_subnet_cidr, var.private_subnet_cidr]
}

# GKE Cluster
resource "google_container_cluster" "blockchain_cluster" {
  name     = "${var.project_name}-cluster"
  location = var.region

  # We can't create a cluster with no node pool defined, but we want to only use
  # separately managed node pools. So we create the smallest possible default
  # node pool and immediately delete it.
  remove_default_node_pool = true
  initial_node_count       = 1

  network    = google_compute_network.blockchain_vpc.name
  subnetwork = google_compute_subnetwork.public_subnet.name

  # IP allocation policy
  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  # Network policy
  network_policy {
    enabled = true
  }

  # Workload Identity
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # Private cluster config
  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = var.master_cidr
  }

  # Master authorized networks
  master_authorized_networks_config {
    dynamic "cidr_blocks" {
      for_each = var.allowed_k8s_cidrs
      content {
        cidr_block = cidr_blocks.value
      }
    }
  }

  # Addons
  addons_config {
    http_load_balancing {
      disabled = false
    }

    horizontal_pod_autoscaling {
      disabled = false
    }

    network_policy_config {
      disabled = false
    }
  }

  # Logging and monitoring
  logging_service    = "logging.googleapis.com/kubernetes"
  monitoring_service = "monitoring.googleapis.com/kubernetes"

  # Database encryption
  database_encryption {
    state    = "ENCRYPTED"
    key_name = google_kms_crypto_key.gke_key.id
  }

  # Maintenance policy
  maintenance_policy {
    recurring_window {
      start_time = "2023-01-01T02:00:00Z"
      end_time   = "2023-01-01T06:00:00Z"
      recurrence = "FREQ=WEEKLY;BYDAY=SA"
    }
  }
}

# GKE Node Pool
resource "google_container_node_pool" "blockchain_nodes" {
  name       = "${var.project_name}-nodes"
  location   = var.region
  cluster    = google_container_cluster.blockchain_cluster.name
  node_count = var.node_count

  node_config {
    preemptible  = var.preemptible_nodes
    machine_type = var.node_machine_type

    # Google recommends custom service accounts that have cloud-platform scope and permissions granted via IAM Roles.
    service_account = google_service_account.gke_nodes.email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]

    labels = {
      project = var.project_name
      env     = var.environment
    }

    tags = ["blockchain-node", "gke-node"]

    # Workload Identity
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    disk_size_gb = var.node_disk_size
    disk_type    = "pd-ssd"
    image_type   = "COS_CONTAINERD"
  }

  # Auto-scaling
  autoscaling {
    min_node_count = var.node_min_count
    max_node_count = var.node_max_count
  }

  # Auto-upgrade and auto-repair
  management {
    auto_repair  = true
    auto_upgrade = true
  }

  # Upgrade settings
  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }
}

# Cloud Storage Bucket for backups
resource "google_storage_bucket" "blockchain_backups" {
  name     = "${var.project_name}-backups-${random_id.bucket_suffix.hex}"
  location = var.region

  # Prevent accidental deletion
  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type = "Delete"
    }
  }

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = google_kms_crypto_key.storage_key.id
  }

  uniform_bucket_level_access = true
}

# KMS Key Ring
resource "google_kms_key_ring" "blockchain_keyring" {
  name     = "${var.project_name}-keyring"
  location = var.region
}

# KMS Keys
resource "google_kms_crypto_key" "gke_key" {
  name     = "${var.project_name}-gke-key"
  key_ring = google_kms_key_ring.blockchain_keyring.id

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_kms_crypto_key" "storage_key" {
  name     = "${var.project_name}-storage-key"
  key_ring = google_kms_key_ring.blockchain_keyring.id

  lifecycle {
    prevent_destroy = true
  }
}

# Service Accounts
resource "google_service_account" "gke_nodes" {
  account_id   = "${var.project_name}-gke-nodes"
  display_name = "GKE Nodes Service Account"
}

# IAM bindings for GKE nodes
resource "google_project_iam_member" "gke_nodes_worker" {
  project = var.project_id
  role    = "roles/container.nodeServiceAccount"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

resource "google_project_iam_member" "gke_nodes_registry" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# Random ID for unique bucket naming
resource "random_id" "bucket_suffix" {
  byte_length = 4
}