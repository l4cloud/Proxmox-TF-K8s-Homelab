provider "proxmox" {
  endpoint  = "https://192.168.50.200:8006/"
  api_token = var.api_token
  insecure  = true
  ssh {
    agent    = true
    username = "root" # PAM user on the Proxmox node; required with API token auth
  }
}
