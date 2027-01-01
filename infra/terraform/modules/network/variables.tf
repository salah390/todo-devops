variable "name_prefix" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "admin_source_cidr" {
  description = "Trusted source CIDR allowed to connect over SSH."
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
