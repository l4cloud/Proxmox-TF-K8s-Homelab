data "local_file" "ssh_public_key" {
  filename = var.id_pub
}

resource "proxmox_virtual_environment_vm" "test" {
  name      = "test-ubuntu"
  node_name = "ctn"

  stop_on_destroy = true


  initialization {
    datastore_id = "local-zfs"

    ip_config {
      ipv4 {
        address = "192.168.50.134/24"
        gateway = "192.168.50.1"
      }
    }

    user_account {
      username = "ubuntu"
      keys     = [trimspace(data.local_file.ssh_public_key.content)]
    }
  }

  memory {
    dedicated = 2048
    floating  = 2048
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
  content_type = "import"
  datastore_id = "local"
  node_name    = "ctn"
  url          = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
  file_name    = "jammy-server-cloudimg-amd64.qcow2"
}
