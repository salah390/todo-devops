variable "location" {
  description = "Azure region verified as available to the subscription."
  type        = string
}

variable "name_prefix" {
  description = "Short prefix for the Terraform state resource group."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{2,12}$", var.name_prefix))
    error_message = "name_prefix must be 2-12 lowercase letters, digits, or hyphens."
  }
}

variable "storage_account_name" {
  description = "Globally unique 3-24 character lowercase storage account name."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must be 3-24 lowercase letters or digits."
  }
}

variable "tags" {
  description = "Resource tags."
  type        = map(string)
  default     = {}
}
