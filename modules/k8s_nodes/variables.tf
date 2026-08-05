variable "node_cidrs" {
  type = list(string)
}

variable "api_token" {
  type      = string
  sensitive = true
}

variable "gateway" {
  type = string
}

variable "id_pub" {
  type = string

}

variable "k8s_version" {
  description = "Kubernetes version installed on each node (must exist on pkgs.k8s.io)"
  type        = string
  default     = "1.36.3"
}

variable "memory_mb" {
  description = "RAM per node in megabytes"
  type        = number
  default     = 2048
}

variable "control_plane_ip" {
  description = "Static IP of the control-plane node"
  type        = string
  default     = "192.168.50.133"
}

variable "cpu_cores" {
  description = "CPU cores for the control-plane node"
  type        = number
  default     = 2
}
