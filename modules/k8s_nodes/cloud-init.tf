# Derive the pkgs.k8s.io repo channel (e.g. "1.36") from the full version (e.g. "1.36.3").
locals {
  k8s_major_minor = join(".", slice(split(".", var.k8s_version), 0, 2))
}

# One user-data snippet per node. Each snippet carries the node hostname plus a
# first-boot script that installs containerd + kubelet/kubeadm/kubectl.
# content_type "snippets" is uploaded over SSH (stream mode) to the node.
resource "proxmox_virtual_environment_file" "k8s_user_data" {
  count        = length(var.node_cidrs)
  content_type = "snippets"
  datastore_id = "local"
  node_name    = "ctn"

  source_raw {
    data = templatefile("${path.module}/files/k8s-node-user-data.yaml.tftpl", {
      hostname    = "knode-${count.index + 1}"
      ssh_pubkey  = trimspace(data.local_file.ssh_public_key.content)
      k8s_version = var.k8s_version
      k8s_repo    = local.k8s_major_minor
    })
    file_name = "k8s-node-${count.index + 1}-user-data.yaml"
  }
}
