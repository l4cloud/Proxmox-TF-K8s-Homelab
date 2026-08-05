data "local_file" "ssh_public_key" {
  filename = var.id_pub
}

resource "proxmox_virtual_environment_vm" "test" {
  count     = length(var.node_cidrs)
  name      = "knode-${count.index + 1}"
  node_name = "ctn"

  stop_on_destroy = true

  memory {
    dedicated = var.memory_mb
    floating  = var.memory_mb
  }

  initialization {
    datastore_id = "local-zfs"

    ip_config {
      ipv4 {
        address = "${var.node_cidrs[count.index]}/24"
        gateway = var.gateway
      }
    }

    # User + SSH key now live in the user-data snippet (PVE replaces its
    # generated user-data with the snippet, so user_account would be dropped).
    # The snippet also auto-installs containerd + kubelet/kubeadm/kubectl.
    user_data_file_id = proxmox_virtual_environment_file.k8s_user_data[count.index].id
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

resource "proxmox_download_file" "ubuntu_cloud_image" {
  # overwrite = false: reuse the image already on the datastore instead of
  # re-downloading (the earlier apply left the file on the host).
  overwrite    = false
  content_type = "import"
  datastore_id = "local"
  node_name    = "ctn"
  url          = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
  file_name    = "jammy-server-cloudimg-amd64.qcow2"
}
