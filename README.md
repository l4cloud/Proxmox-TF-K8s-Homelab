# Proxmox Kubernetes Cluster (Terraform)

Terraform configuration that provisions a single-node control-plane
Kubernetes cluster on a Proxmox VE host. It creates one **control-plane VM**
(`kmaster`) and **N worker VMs** (`knode-1`, `knode-2`, ... — one per entry in
`node_ips`) on the Proxmox node, and fully bootstraps them with
`kubeadm` + Flannel CNI via cloud-init.

- **Provider:** [`bpg/proxmox`](https://registry.terraform.io/providers/bpg/proxmox) `~> 0.111.1`
- **Base image:** Ubuntu 22.04 (Jammy) cloud image
- **Runtime:** containerd `1.7.x` (pinned — see below)
- **Kubernetes:** `1.36.3` (configurable), installed from the official
  `pkgs.k8s.io` apt repository

## Architecture

```
                      ┌─────────────────────────────────────────┐
                      │            Proxmox node "ctn"            │
                      │            192.168.50.200               │
                      │                                         │
                      │  ┌───────────────────────────────────┐  │
                      │  │ kmaster  (control-plane, 1 CPU)    │  │
                      │  │ 192.168.50.133  2 GB / 20 GB       │  │
                      │  │  kubeadm init + Flannel CNI        │  │
                      │  └──────────────┬────────────────────┘  │
                      │                 │                       │
                      │  ┌──────────────┴────────────────────┐  │
                      │  │ knode-1    knode-2    knode-3      │  │
                      │  │  (workers, 1 per entry in node_ips)│  │
                      │  │  2 GB / 20 GB each                │  │
                      │  └───────────────────────────────────┘  │
                      └─────────────────────────────────────────┘
```

Each VM boots from a shared, downloaded Ubuntu cloud image and is configured
entirely through cloud-init **user-data snippets** uploaded to the Proxmox node:

1. **Network:** static IP `/24` on `vmbr0` with the configured gateway.
2. **User/SSH:** `ubuntu` user with your public key (root login kept enabled).
3. **Kernel prereqs:** `overlay` + `br_netfilter` modules and the k8s sysctls.
4. **containerd:** installed and restarted with an explicit CRI config
   (`SystemdCgroup = true`, `pause:3.10`).
5. **kubelet/kubeadm/kubectl:** pinned via `apt-mark hold` to avoid silent
   upgrades.
6. **Control plane only:** `kubeadm init`, per-user `kubectl` config, Flannel
   CNI, and a saved `join-command.txt`.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) `>= 1.5`
- A Proxmox VE node (the config targets node `ctn`, edit as needed)
- Proxmox **API token** (see [Setup](#setup))
- **SSH agent** running, or the account Terraform runs as needs access to the
  Proxmox host over SSH (the provider uses `ssh.agent = true` for file uploads)
- A public key file (referenced by `id_pub`)

## Setup

### 1. Create a Proxmox API token

In the Proxmox web UI: **Datacenter > Permissions > API Tokens**.

Create a token for `root@pam` (or a PAM/Proxmox user) and grant it at least
these privileges on `/` (the `PVEVMAdmin` role works):

```
VM.Allocate, VM.Clone, VM.Config.Network, VM.Config.Options,
VM.Migrate, VM.PowerMgmt, VM.Audit
```

Copy the token (shown once — it looks like `root@pam!terraform=e9648a82-...`).

### 2. Configure variables

Copy the example file and fill in real values:

```sh
cp terraform.tfvars.example terraform.tfvars
```

`terraform.tfvars` is gitignored. Never commit real tokens.

### 3. Prepare the SSH key path

`main.tf` references your public key:

```hcl
id_pub = "/home/lu/.ssh/id_main.pub"
```

Point this at your own key, and make sure the matching private key is loaded in
your SSH agent (`ssh-add -l`).

### 4. Initialize

```sh
terraform init
```

## Usage

```sh
# Preview the changes
terraform plan

# Provision the cluster
terraform apply

# Remove everything (VMs are stopped on destroy)
terraform destroy
```

### What you get

| Resource                       | Name        | Spec                     |
| ------------------------------ | ----------- | ------------------------ |
| Control-plane VM               | `kmaster`   | 1 VM, `cpu_cores` cores, `memory_mb` RAM, 20 GB disk |
| Worker VMs (one per `node_ips`) | `knode-N`   | 1 core, `memory_mb` RAM, 20 GB disk |
| User-data snippet per node     | `k8s_node_N`| `snippets` on datastore `local` |
| Cloud image                    | `jammy...qcow2` | downloaded to datastore `local` |

### Accessing the cluster

SSH in as `ubuntu`:

```sh
ssh ubuntu@192.168.50.133
```

Once inside, use the saved admin config:

```sh
sudo chmod 644 /etc/kubernetes/admin.conf
export KUBECONFIG=/etc/kubernetes/admin.conf
kubectl get nodes
```

Or copy the config to your workstation:

```sh
scp ubuntu@192.168.50.133:/home/ubuntu/.kube/config ~/.kube/proxmox
kubectl --kubeconfig ~/.kube/proxmox get nodes
```

### Adding a worker after the fact

The control plane writes a ready-made join command during bootstrap:

```sh
ssh ubuntu@192.168.50.133 'cat /home/ubuntu/join-command.txt'
```

Run the output as `ubuntu` (with `sudo`) on any additional node with
`kubelet`/`kubeadm` installed, or add another IP to `node_ips` and re-apply.

## Variables

### Root module (`variables.tf`)

| Variable    | Type          | Default   | Description                                    |
| ----------- | ------------- | --------- | ---------------------------------------------- |
| `api_token` | `string`      | —         | Proxmox API token (`sensitive`)                |
| `node_ips`  | `list(string)` | —       | Static IPs; one worker VM is created per entry |
| `gateway`   | `string`      | `192.168.50.1` | Default gateway for every VM              |

### `modules/k8s_nodes`

| Variable           | Type          | Default          | Description |
| ------------------ | ------------- | ---------------- | ----------- |
| `node_cidrs`       | `list(string)` | —              | Worker IPs (see `node_ips`) |
| `api_token`        | `string`      | —                | Proxmox API token (`sensitive`) |
| `gateway`          | `string`      | —                | Default gateway |
| `id_pub`           | `string`      | —                | Path to the SSH **public** key |
| `k8s_version`      | `string`      | `1.36.3`         | K8s version, must exist on `pkgs.k8s.io` |
| `memory_mb`        | `number`      | `2048`           | RAM per node |
| `control_plane_ip` | `string`      | `192.168.50.133` | Static IP of the control-plane VM |
| `cpu_cores`        | `number`      | `2`              | Cores for the control-plane VM |

### Hardcoded values (edit the module)

| Setting            | Location                                | Value |
| ------------------ | --------------------------------------- | ----- |
| Proxmox host/node  | `modules/k8s_nodes/providers.tf`, `main.tf`-level providers, `*.tf` `node_name` | `ctn`, `192.168.50.200:8006` |
| Worker CPU cores   | worker VM block in `instance1.tf`       | 1 (not variable-driven) |
| Disk size          | VM `disk` blocks                        | 20 GB |
| Datastores         | VM `disk.datastore_id` / `initialization.datastore_id` | `local-zfs`; snippets/image on `local` |
| Network bridge     | `network_device`                        | `vmbr0` |
| Pod CIDR           | control-plane init script               | `10.244.0.0/16` |
| containerd version | both user-data templates                | `1.7.29-1~ubuntu.22.04~jammy` |

## Directory structure

```
.
├── main.tf                      # Root module call for k8s_nodes
├── providers.tf                 # Proxmox provider config (endpoint, token, SSH)
├── variables.tf                 # Root inputs
├── versions.tf                  # Terraform + provider version constraints
├── terraform.tfvars             # Real values (gitignored)
├── terraform.tfvars.example     # Template, safe to commit
└── modules/
    └── k8s_nodes/
        ├── versions.tf          # Module version constraints
        ├── variables.tf         # Module inputs
        ├── providers.tf         # Module-level provider config
        ├── control-plane.tf     # kmaster VM + its user-data snippet
        ├── cloud-init.tf        # Worker user-data snippets
        ├── instance1.tf         # Worker VMs + cloud image download
        └── files/
            ├── k8s-node-user-data.yaml.tftpl
            └── k8s-control-plane-user-data.yaml.tftpl
```

> `modules/instance1.tf` is a leftover standalone test VM (`test-ubuntu`) and is
> **not** referenced by the root module — it is not applied.

## Troubleshooting

### `kubelet` in CrashLoopBackOff on workers

Expected for nodes that haven't joined a cluster yet (`kubeadm join` pending).
Once joined, it stabilizes.

### kubeadm preflight: `unknown service runtime.v1.RuntimeService`

containerd 2.x changed the default CRI registration. The user-data templates pin
`containerd.io=1.7.29-1~ubuntu.22.04~jammy` and write an explicit
`/etc/containerd/config.toml` to avoid this. If you upgrade the pin, keep a
1.7.x version or add the `enable_cri` config for 2.x.

### containerd config changes not taking effect

The `containerd.io` package auto-starts the service during install, so the
scripts `systemctl restart containerd` after writing `/etc/containerd/config.toml`.

### Cloud image re-download

`proxmox_download_file.ubuntu_cloud_image` uses `overwrite = false`, so the
image downloaded on the first apply is reused on later runs.

### Terraform can't SSH to upload snippets

The provider uploads snippet files over SSH. Start the agent and add your key:

```sh
eval "$(ssh-agent)"
ssh-add ~/.ssh/id_main
```

## Security notes

- `terraform.tfvars` (contains the API token) and `.tfstate` files are
  gitignored — do not remove these rules.
- The API token is marked `sensitive = true` and the root `.gitignore` blocks
  keys, `.env`, plans, and overrides.
- If a token or key was ever committed, rotate it immediately (the token is
  shown in the file history and must be treated as compromised).
- The provider uses `insecure = true` against the Proxmox API (`https` with a
  self-signed cert). For production, pin a real certificate and drop
  `insecure`.
- Worker node CPU cores are fixed at 1 in `modules/k8s_nodes/instance1.tf`; the
  module variable only drives the control-plane core count.
