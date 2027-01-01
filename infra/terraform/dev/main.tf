resource "azurerm_resource_group" "app" {
  name     = "${var.name_prefix}-${var.environment}-rg"
  location = var.location
  tags     = local.common_tags
}

module "network" {
  source = "../modules/network"

  name_prefix        = "${var.name_prefix}-${var.environment}"
  location           = var.location
  resource_group_name = azurerm_resource_group.app.name
  admin_source_cidr  = var.admin_source_cidr
  tags               = local.common_tags
}

module "k3s_vm" {
  source = "../modules/k3s-vm"

  name_prefix          = "${var.name_prefix}-${var.environment}"
  location             = var.location
  resource_group_name  = azurerm_resource_group.app.name
  subnet_id            = module.network.subnet_id
  vm_size              = var.vm_size
  admin_username       = var.admin_username
  ssh_public_key       = var.ssh_public_key
  os_disk_size_gb      = var.os_disk_size_gb
  tags                 = local.common_tags
}

locals {
  common_tags = merge(var.tags, {
    project     = "todo-devops"
    environment = var.environment
    managed-by  = "terraform"
  })
}
