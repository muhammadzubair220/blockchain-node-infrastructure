# Azure Infrastructure Module for Blockchain Nodes
# Professional Terraform module with best practices

terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 2.0"
    }
  }
}

# Data sources
data "azurerm_client_config" "current" {}

# Resource Group
resource "azurerm_resource_group" "blockchain_rg" {
  name     = "${var.project_name}-rg"
  location = var.location

  tags = var.common_tags
}

# Virtual Network
resource "azurerm_virtual_network" "blockchain_vnet" {
  name                = "${var.project_name}-vnet"
  address_space       = [var.vnet_cidr]
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name

  tags = var.common_tags
}

# Public Subnet
resource "azurerm_subnet" "public_subnet" {
  name                 = "${var.project_name}-public-subnet"
  resource_group_name  = azurerm_resource_group.blockchain_rg.name
  virtual_network_name = azurerm_virtual_network.blockchain_vnet.name
  address_prefixes     = [var.public_subnet_cidr]
}

# Private Subnet
resource "azurerm_subnet" "private_subnet" {
  name                 = "${var.project_name}-private-subnet"
  resource_group_name  = azurerm_resource_group.blockchain_rg.name
  virtual_network_name = azurerm_virtual_network.blockchain_vnet.name
  address_prefixes     = [var.private_subnet_cidr]
}

# AKS Subnet
resource "azurerm_subnet" "aks_subnet" {
  name                 = "${var.project_name}-aks-subnet"
  resource_group_name  = azurerm_resource_group.blockchain_rg.name
  virtual_network_name = azurerm_virtual_network.blockchain_vnet.name
  address_prefixes     = [var.aks_subnet_cidr]
}

# Public IP for NAT Gateway
resource "azurerm_public_ip" "nat_gateway_ip" {
  name                = "${var.project_name}-nat-ip"
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = var.common_tags
}

# NAT Gateway
resource "azurerm_nat_gateway" "blockchain_nat" {
  name                    = "${var.project_name}-nat"
  location                = azurerm_resource_group.blockchain_rg.location
  resource_group_name     = azurerm_resource_group.blockchain_rg.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 10

  tags = var.common_tags
}

# Associate Public IP to NAT Gateway
resource "azurerm_nat_gateway_public_ip_association" "nat_gateway_ip_assoc" {
  nat_gateway_id       = azurerm_nat_gateway.blockchain_nat.id
  public_ip_address_id = azurerm_public_ip.nat_gateway_ip.id
}

# Associate NAT Gateway to Private Subnet
resource "azurerm_subnet_nat_gateway_association" "private_subnet_nat" {
  subnet_id      = azurerm_subnet.private_subnet.id
  nat_gateway_id = azurerm_nat_gateway.blockchain_nat.id
}

# Network Security Groups
resource "azurerm_network_security_group" "blockchain_nodes_nsg" {
  name                = "${var.project_name}-nodes-nsg"
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name

  # Bitcoin P2P
  security_rule {
    name                       = "Bitcoin-P2P"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8333"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Bitcoin RPC (internal only)
  security_rule {
    name                       = "Bitcoin-RPC"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8332"
    source_address_prefix      = var.vnet_cidr
    destination_address_prefix = "*"
  }

  # Ethereum P2P
  security_rule {
    name                       = "Ethereum-P2P"
    priority                   = 1003
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "30303"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Ethereum RPC (internal only)
  security_rule {
    name                       = "Ethereum-RPC"
    priority                   = 1004
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["8545", "8546"]
    source_address_prefix      = var.vnet_cidr
    destination_address_prefix = "*"
  }

  # Solana P2P
  security_rule {
    name                       = "Solana-P2P"
    priority                   = 1005
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8000-8020"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # SSH (from bastion only)
  security_rule {
    name                       = "SSH"
    priority                   = 1006
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.public_subnet_cidr
    destination_address_prefix = "*"
  }

  tags = var.common_tags
}

# Associate NSG to Private Subnet
resource "azurerm_subnet_network_security_group_association" "private_subnet_nsg" {
  subnet_id                 = azurerm_subnet.private_subnet.id
  network_security_group_id = azurerm_network_security_group.blockchain_nodes_nsg.id
}

# Azure AD Application for AKS
resource "azuread_application" "aks_app" {
  display_name = "${var.project_name}-aks-app"
}

# Azure AD Service Principal for AKS
resource "azuread_service_principal" "aks_sp" {
  application_id = azuread_application.aks_app.application_id
}

# Service Principal Password
resource "azuread_service_principal_password" "aks_sp_password" {
  service_principal_id = azuread_service_principal.aks_sp.object_id
}

# Role Assignment for AKS Service Principal
resource "azurerm_role_assignment" "aks_sp_contributor" {
  scope                = azurerm_resource_group.blockchain_rg.id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.aks_sp.object_id
}

# AKS Cluster
resource "azurerm_kubernetes_cluster" "blockchain_cluster" {
  name                = "${var.project_name}-aks"
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name
  dns_prefix          = "${var.project_name}-aks"
  kubernetes_version  = var.kubernetes_version

  default_node_pool {
    name                = "default"
    node_count          = var.node_count
    vm_size             = var.node_vm_size
    vnet_subnet_id      = azurerm_subnet.aks_subnet.id
    enable_auto_scaling = true
    min_count           = var.node_min_count
    max_count           = var.node_max_count
    os_disk_size_gb     = var.node_disk_size

    tags = var.common_tags
  }

  service_principal {
    client_id     = azuread_application.aks_app.application_id
    client_secret = azuread_service_principal_password.aks_sp_password.value
  }

  network_profile {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
    service_cidr      = var.service_cidr
    dns_service_ip    = var.dns_service_ip
  }

  # Enable RBAC
  role_based_access_control_enabled = true

  # Enable Azure AD integration
  azure_active_directory_role_based_access_control {
    managed = true
  }

  # Enable monitoring
  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.blockchain_logs.id
  }

  tags = var.common_tags
}

# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "blockchain_logs" {
  name                = "${var.project_name}-logs"
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = var.common_tags
}

# Key Vault
resource "azurerm_key_vault" "blockchain_kv" {
  name                = "${var.project_name}-kv-${random_id.kv_suffix.hex}"
  location            = azurerm_resource_group.blockchain_rg.location
  resource_group_name = azurerm_resource_group.blockchain_rg.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  # Enable for deployment, disk encryption, and template deployment
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true

  # Purge protection
  purge_protection_enabled = true

  # Access policy for current user
  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id

    key_permissions = [
      "Get", "List", "Update", "Create", "Import", "Delete", "Recover", "Backup", "Restore"
    ]

    secret_permissions = [
      "Get", "List", "Set", "Delete", "Recover", "Backup", "Restore"
    ]

    certificate_permissions = [
      "Get", "List", "Update", "Create", "Import", "Delete", "Recover", "Backup", "Restore"
    ]
  }

  tags = var.common_tags
}

# Storage Account for backups
resource "azurerm_storage_account" "blockchain_storage" {
  name                     = "${var.project_name}storage${random_id.storage_suffix.hex}"
  resource_group_name      = azurerm_resource_group.blockchain_rg.name
  location                 = azurerm_resource_group.blockchain_rg.location
  account_tier             = "Standard"
  account_replication_type = "GRS"

  # Enable blob encryption
  blob_properties {
    versioning_enabled = true
    delete_retention_policy {
      days = 7
    }
  }

  tags = var.common_tags
}

# Storage Container for backups
resource "azurerm_storage_container" "blockchain_backups" {
  name                  = "backups"
  storage_account_name  = azurerm_storage_account.blockchain_storage.name
  container_access_type = "private"
}

# Random IDs for unique naming
resource "random_id" "kv_suffix" {
  byte_length = 4
}

resource "random_id" "storage_suffix" {
  byte_length = 4
}