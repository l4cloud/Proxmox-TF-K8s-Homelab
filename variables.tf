variable "api_token" {
  type      = string
  sensitive = true
}

variable "node_ips" {
  description = "Static IPs — one VM is created per IP"
  type        = list(string)
}

variable "gateway" {
  type    = string
  default = "192.168.50.1"
}
