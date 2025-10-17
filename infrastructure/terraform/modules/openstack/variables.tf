# OpenStack Module Variables

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "blockchain-infra"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "public_subnet_cidr" {
  description = "CIDR block for public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for private subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "external_network_id" {
  description = "ID of the external network"
  type        = string
}

variable "image_name" {
  description = "Name of the base image"
  type        = string
  default     = "Ubuntu 22.04"
}

variable "node_flavor" {
  description = "Flavor for compute instances"
  type        = string
  default     = "m1.medium"
}

variable "master_count" {
  description = "Number of Kubernetes master nodes"
  type        = number
  default     = 1
}

variable "worker_count" {
  description = "Number of Kubernetes worker nodes"
  type        = number
  default     = 2
}

variable "storage_volume_count" {
  description = "Number of storage volumes"
  type        = number
  default     = 3
}

variable "storage_volume_size" {
  description = "Size of storage volumes in GB"
  type        = number
  default     = 100
}

variable "floating_ip_pool" {
  description = "Name of the floating IP pool"
  type        = string
  default     = "public"
}

variable "public_key" {
  description = "Public SSH key"
  type        = string
}

variable "dns_nameservers" {
  description = "List of DNS nameservers"
  type        = list(string)
  default     = ["8.8.8.8", "8.8.4.4"]
}