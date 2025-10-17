# OpenStack Infrastructure Module for Blockchain Nodes
# Professional Terraform module with best practices

terraform {
  required_version = ">= 1.5"
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.54"
    }
  }
}

# Data sources
data "openstack_images_image_v2" "ubuntu" {
  name        = var.image_name
  most_recent = true
}

data "openstack_compute_flavor_v2" "node_flavor" {
  name = var.node_flavor
}

# Network
resource "openstack_networking_network_v2" "blockchain_network" {
  name           = "${var.project_name}-network"
  admin_state_up = "true"

  tags = [var.project_name, var.environment]
}

# Public Subnet
resource "openstack_networking_subnet_v2" "public_subnet" {
  name       = "${var.project_name}-public-subnet"
  network_id = openstack_networking_network_v2.blockchain_network.id
  cidr       = var.public_subnet_cidr
  ip_version = 4

  allocation_pool {
    start = cidrhost(var.public_subnet_cidr, 10)
    end   = cidrhost(var.public_subnet_cidr, 200)
  }

  dns_nameservers = var.dns_nameservers

  tags = [var.project_name, var.environment, "public"]
}

# Private Subnet
resource "openstack_networking_subnet_v2" "private_subnet" {
  name       = "${var.project_name}-private-subnet"
  network_id = openstack_networking_network_v2.blockchain_network.id
  cidr       = var.private_subnet_cidr
  ip_version = 4

  allocation_pool {
    start = cidrhost(var.private_subnet_cidr, 10)
    end   = cidrhost(var.private_subnet_cidr, 200)
  }

  dns_nameservers = var.dns_nameservers

  tags = [var.project_name, var.environment, "private"]
}

# Router
resource "openstack_networking_router_v2" "blockchain_router" {
  name                = "${var.project_name}-router"
  admin_state_up      = true
  external_network_id = var.external_network_id

  tags = [var.project_name, var.environment]
}

# Router Interface for Public Subnet
resource "openstack_networking_router_interface_v2" "public_interface" {
  router_id = openstack_networking_router_v2.blockchain_router.id
  subnet_id = openstack_networking_subnet_v2.public_subnet.id
}

# Router Interface for Private Subnet
resource "openstack_networking_router_interface_v2" "private_interface" {
  router_id = openstack_networking_router_v2.blockchain_router.id
  subnet_id = openstack_networking_subnet_v2.private_subnet.id
}

# Security Groups
resource "openstack_networking_secgroup_v2" "blockchain_nodes_sg" {
  name        = "${var.project_name}-nodes-sg"
  description = "Security group for blockchain nodes"

  tags = [var.project_name, var.environment, "nodes"]
}

# Bitcoin P2P
resource "openstack_networking_secgroup_rule_v2" "bitcoin_p2p" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8333
  port_range_max    = 8333
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Bitcoin RPC (internal only)
resource "openstack_networking_secgroup_rule_v2" "bitcoin_rpc" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8332
  port_range_max    = 8332
  remote_ip_prefix  = var.private_subnet_cidr
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Ethereum P2P
resource "openstack_networking_secgroup_rule_v2" "ethereum_p2p" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 30303
  port_range_max    = 30303
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Ethereum RPC (internal only)
resource "openstack_networking_secgroup_rule_v2" "ethereum_rpc_http" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8545
  port_range_max    = 8545
  remote_ip_prefix  = var.private_subnet_cidr
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

resource "openstack_networking_secgroup_rule_v2" "ethereum_rpc_ws" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8546
  port_range_max    = 8546
  remote_ip_prefix  = var.private_subnet_cidr
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Solana P2P
resource "openstack_networking_secgroup_rule_v2" "solana_p2p" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8000
  port_range_max    = 8020
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# SSH access
resource "openstack_networking_secgroup_rule_v2" "ssh" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.public_subnet_cidr
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Outbound traffic
resource "openstack_networking_secgroup_rule_v2" "outbound" {
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.blockchain_nodes_sg.id
}

# Bastion Security Group
resource "openstack_networking_secgroup_v2" "bastion_sg" {
  name        = "${var.project_name}-bastion-sg"
  description = "Security group for bastion host"

  tags = [var.project_name, var.environment, "bastion"]
}

resource "openstack_networking_secgroup_rule_v2" "bastion_ssh" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.bastion_sg.id
}

resource "openstack_networking_secgroup_rule_v2" "bastion_outbound" {
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.bastion_sg.id
}

# Key Pair
resource "openstack_compute_keypair_v2" "blockchain_keypair" {
  name       = "${var.project_name}-keypair"
  public_key = var.public_key
}

# Bastion Host
resource "openstack_compute_instance_v2" "bastion" {
  name            = "${var.project_name}-bastion"
  image_id        = data.openstack_images_image_v2.ubuntu.id
  flavor_id       = data.openstack_compute_flavor_v2.node_flavor.id
  key_pair        = openstack_compute_keypair_v2.blockchain_keypair.name
  security_groups = [openstack_networking_secgroup_v2.bastion_sg.name]

  network {
    uuid = openstack_networking_network_v2.blockchain_network.id
  }

  metadata = {
    project     = var.project_name
    environment = var.environment
    role        = "bastion"
  }

  tags = [var.project_name, var.environment, "bastion"]
}

# Floating IP for Bastion
resource "openstack_networking_floatingip_v2" "bastion_fip" {
  pool = var.floating_ip_pool
}

resource "openstack_compute_floatingip_associate_v2" "bastion_fip_assoc" {
  floating_ip = openstack_networking_floatingip_v2.bastion_fip.address
  instance_id = openstack_compute_instance_v2.bastion.id
}

# Kubernetes Master Nodes
resource "openstack_compute_instance_v2" "k8s_master" {
  count           = var.master_count
  name            = "${var.project_name}-k8s-master-${count.index + 1}"
  image_id        = data.openstack_images_image_v2.ubuntu.id
  flavor_id       = data.openstack_compute_flavor_v2.node_flavor.id
  key_pair        = openstack_compute_keypair_v2.blockchain_keypair.name
  security_groups = [openstack_networking_secgroup_v2.blockchain_nodes_sg.name]

  network {
    uuid = openstack_networking_network_v2.blockchain_network.id
  }

  metadata = {
    project     = var.project_name
    environment = var.environment
    role        = "k8s-master"
  }

  tags = [var.project_name, var.environment, "k8s-master"]

  user_data = templatefile("${path.module}/scripts/k8s-master-init.sh", {
    node_index = count.index
  })
}

# Kubernetes Worker Nodes
resource "openstack_compute_instance_v2" "k8s_worker" {
  count           = var.worker_count
  name            = "${var.project_name}-k8s-worker-${count.index + 1}"
  image_id        = data.openstack_images_image_v2.ubuntu.id
  flavor_id       = data.openstack_compute_flavor_v2.node_flavor.id
  key_pair        = openstack_compute_keypair_v2.blockchain_keypair.name
  security_groups = [openstack_networking_secgroup_v2.blockchain_nodes_sg.name]

  network {
    uuid = openstack_networking_network_v2.blockchain_network.id
  }

  metadata = {
    project     = var.project_name
    environment = var.environment
    role        = "k8s-worker"
  }

  tags = [var.project_name, var.environment, "k8s-worker"]

  user_data = templatefile("${path.module}/scripts/k8s-worker-init.sh", {
    node_index = count.index
  })
}

# Block Storage for persistent volumes
resource "openstack_blockstorage_volume_v3" "blockchain_storage" {
  count = var.storage_volume_count
  name  = "${var.project_name}-storage-${count.index + 1}"
  size  = var.storage_volume_size

  metadata = {
    project     = var.project_name
    environment = var.environment
    purpose     = "blockchain-data"
  }
}

# Object Storage Container for backups
resource "openstack_objectstorage_container_v1" "blockchain_backups" {
  name = "${var.project_name}-backups"

  metadata = {
    project     = var.project_name
    environment = var.environment
    purpose     = "backups"
  }
}

# Load Balancer
resource "openstack_lb_loadbalancer_v2" "blockchain_lb" {
  name          = "${var.project_name}-lb"
  vip_subnet_id = openstack_networking_subnet_v2.public_subnet.id

  tags = [var.project_name, var.environment, "loadbalancer"]
}

# Load Balancer Listener
resource "openstack_lb_listener_v2" "blockchain_listener" {
  name            = "${var.project_name}-listener"
  protocol        = "HTTP"
  protocol_port   = 80
  loadbalancer_id = openstack_lb_loadbalancer_v2.blockchain_lb.id
}

# Load Balancer Pool
resource "openstack_lb_pool_v2" "blockchain_pool" {
  name        = "${var.project_name}-pool"
  protocol    = "HTTP"
  lb_method   = "ROUND_ROBIN"
  listener_id = openstack_lb_listener_v2.blockchain_listener.id
}

# Floating IP for Load Balancer
resource "openstack_networking_floatingip_v2" "lb_fip" {
  pool = var.floating_ip_pool
}

resource "openstack_networking_floatingip_associate_v2" "lb_fip_assoc" {
  floating_ip = openstack_networking_floatingip_v2.lb_fip.address
  port_id     = openstack_lb_loadbalancer_v2.blockchain_lb.vip_port_id
}