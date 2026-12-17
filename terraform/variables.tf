variable "docker_host" {
  description = "Docker daemon socket used by the provider"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "name_prefix" {
  description = "Prefix for every Terraform-managed resource (keeps them separate from Lab 1/Lab 2 resources)"
  type        = string
  default     = "tf-taskflow"
}

variable "environment" {
  description = "Environment label applied to all resources"
  type        = string
  default     = "lab3"
}

variable "config_revision" {
  description = "Free-form revision label on the web container (used for the modification test)"
  type        = string
  default     = "2"
}

variable "registry" {
  description = "Registry that holds the TaskFlow images pushed in Lab 2"
  type        = string
  default     = "localhost:5000"
}

variable "app_version" {
  description = "TaskFlow image tag"
  type        = string
  default     = "1.0.0"
}

variable "web_host_port" {
  description = "Host port for the TaskFlow web entry point (Lab 1 uses 80, so a different port avoids conflicts)"
  type        = number
  default     = 8090
}

variable "network_subnet" {
  description = "Subnet of the Terraform-managed bridge network"
  type        = string
  default     = "172.28.0.0/24"
}

variable "db_name" {
  description = "PostgreSQL database name"
  type        = string
  default     = "taskflow"
}

variable "db_user" {
  description = "PostgreSQL user"
  type        = string
  default     = "taskflow_user"
}
