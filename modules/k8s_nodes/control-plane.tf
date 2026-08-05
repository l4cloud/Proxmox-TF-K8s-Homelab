# Control-plane cloud-init snippet — bootstraps the cluster with kubeadm init.
resource "proxmox_virtual_environment_file" "k8s_control_plane_user_data" {
  content_type = "snippets"
  datastore_id = "local"
  node_name    = "ctn"

  source_raw {
    data = templatefile("${path.module}/files/k8s-control-plane-user-data.yaml.tftpl", {
      ssh_pubkey       = trimspace(data.local_file.ssh_public_key.content)
      k8s_version      = var.k8s_version
      k8s_repo         = local.k8s_major_minor
      control_plane_ip = var.control_plane_ip
    })
    file_name = "k8s-control-plane-user-data.yaml"
  }
}

# The control-plane VM: 2 cores, same 2 GB RAM as workers, static IP.
resource "proxmox_virtual_environment_vm" "control_plane" {
  name      = "kmaster"
  node_name = "ctn"

  stop_on_destroy = true

  cpu {
    cores = var.cpu_cores
  }

  memory {
    dedicated = var.memory_mb
    floating  = var.memory_mb
  }

  initialization {
    datastore_id = "local-zfs"

    ip_config {
      ipv4 {
        address = "${var.control_plane_ip}/24"
        gateway = var.gateway
      }
    }

    user_data_file_id = proxmox_virtual_environment_file.k8s_control_plane_user_data.id
  }

  disk {
    datastore_id = "local-zfs"
    import_from  = proxmox_download_file.ubuntu_cloud_image.id
    interface    = "virtio0"
    iothread     = true
    discard      = "on"
    size         = 20
  }

  network_device {
    bridge = "vmbr0"
  }
}
