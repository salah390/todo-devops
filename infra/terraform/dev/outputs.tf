output "public_ip" {
  description = "Public IP of the K3s node; SSH is limited by admin_source_cidr."
  value       = module.k3s_vm.public_ip
}

output "admin_username" {
  value = var.admin_username
}

output "resource_group_name" {
  value = azurerm_resource_group.app.name
}
