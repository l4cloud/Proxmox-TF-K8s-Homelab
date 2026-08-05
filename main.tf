module "k8s_nodes" {
  source           = "./modules/k8s_nodes/"
  api_token        = var.api_token
  node_cidrs       = var.node_ips
  gateway          = "192.168.50.1"
  id_pub           = "/home/lu/.ssh/id_main.pub"
  control_plane_ip = "192.168.50.133"
}
