# OpenStack Module Outputs

output "network_id" {
  description = "ID of the network"
  value       = openstack_networking_network_v2.blockchain_network.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = openstack_networking_subnet_v2.public_subnet.id
}

output "private_subnet_id" {
  description = "ID of the private subnet"
  value       = openstack_networking_subnet_v2.private_subnet.id
}

output "router_id" {
  description = "ID of the router"
  value       = openstack_networking_router_v2.blockchain_router.id
}

output "bastion_floating_ip" {
  description = "Floating IP of the bastion host"
  value       = openstack_networking_floatingip_v2.bastion_fip.address
}

output "bastion_instance_id" {
  description = "ID of the bastion instance"
  value       = openstack_compute_instance_v2.bastion.id
}

output "master_instance_ids" {
  description = "IDs of the master instances"
  value       = openstack_compute_instance_v2.k8s_master[*].id
}

output "worker_instance_ids" {
  description = "IDs of the worker instances"
  value       = openstack_compute_instance_v2.k8s_worker[*].id
}

output "load_balancer_floating_ip" {
  description = "Floating IP of the load balancer"
  value       = openstack_networking_floatingip_v2.lb_fip.address
}

output "storage_container_name" {
  description = "Name of the storage container"
  value       = openstack_objectstorage_container_v1.blockchain_backups.name
}

output "ssh_connection_command" {
  description = "SSH command to connect to bastion"
  value       = "ssh -i ~/.ssh/id_rsa ubuntu@${openstack_networking_floatingip_v2.bastion_fip.address}"
}