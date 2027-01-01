variable "location" {
  description = "Azure region verified as available for this subscription and VM SKU."
  type        = string
}

variable "name_prefix" {
  description = "Short resource naming prefix."
  type        = string
  default     = "tododevops"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "admin_source_cidr" {
  description = "Your public IP in CIDR notation, used to restrict SSH access (for example, 203.0.113.4/32)."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_source_cidr, 0))
    error_message = "admin_source_cidr must be a valid IPv4 or IPv6 CIDR range."
  }
}

variable "vm_size" {
  description = "VM SKU confirmed available and affordable within the student credit."
  type        = string
  default     = "Standard_B2ms"
}

variable "admin_username" {
  description = "Linux administrator name; password authentication is disabled."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "Public SSH key only. Keep the corresponding private key outside Git."
  type        = string
}

variable "os_disk_size_gb" {
  description = "Managed OS disk size in GiB."
  type        = number
  default     = 64

  validation {
    condition     = var.os_disk_size_gb >= 32
    error_message = "The OS disk must be at least 32 GiB."
  }
}

variable "tags" {
  description = "Additional Azure resource tags."
  type        = map(string)
  default     = {}
}
