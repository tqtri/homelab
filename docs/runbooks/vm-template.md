# Runbook: Ubuntu cloud-init VM template

How the Ubuntu 26.04 template (VM 9000) was built on 12 Dec 2026, and how to make a VM from it.

## Why

Installing Ubuntu from the ISO takes about 20 minutes of clicking. A template is a master VM that is never booted, only cloned. It uses Ubuntu's cloud image (Ubuntu preinstalled, no installer) and cloud-init, which configures the user, SSH key and network on first boot from settings Proxmox provides.

## Prerequisites

- An SSH key on the PC: `ssh-keygen -t ed25519` (public key in `%USERPROFILE%\.ssh\id_ed25519.pub`)

## Build the template (on the Proxmox host, as root)

```bash
cd /root
wget https://cloud-images.ubuntu.com/releases/26.04/release/ubuntu-26.04-server-cloudimg-amd64.img
echo '<contents of id_ed25519.pub>' > /root/tri.pub

qm create 9000 --name ubuntu-2604-template --ostype l26 --cores 2 --memory 2048 \
  --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-single --agent enabled=1
qm set 9000 --scsi0 local-lvm:0,import-from=/root/ubuntu-26.04-server-cloudimg-amd64.img,discard=on
qm disk resize 9000 scsi0 32G
qm set 9000 --ide2 local-lvm:cloudinit --boot order=scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --ciuser tri --sshkeys /root/tri.pub --ipconfig0 ip=dhcp
qm template 9000
```

### Fixes added 12 Dec 2026 (Part 2)

The first clone from this template (VM 110) showed two gaps: the cloud image has no QEMU guest agent, so Proxmox could not shut the VM down cleanly, and the VM copied the host's DNS server (`100.100.100.100`, Tailscale's MagicDNS), which the VM cannot reach. Both are now baked into the template:

```bash
pvesm set local --content iso,vztmpl,backup,snippets
mkdir -p /var/lib/vz/snippets
cp cloud-init/vendor.yaml /var/lib/vz/snippets/vendor.yaml   # file from this repo
qm set 9000 --cicustom "vendor=local:snippets/vendor.yaml" --agent enabled=1 \
  --nameserver 192.168.1.1 --searchdomain lan
```

A *vendor snippet* is an extra cloud-init file that runs on each clone's first boot. Ours installs and starts the guest agent. See [`cloud-init/vendor.yaml`](../../cloud-init/vendor.yaml).

| Command | What it does |
| --- | --- |
| `qm create 9000` | Empty VM: 2 cores, 2 GB RAM, VirtIO network on `vmbr0`. ID 9000 keeps templates apart from normal VMs. |
| `import-from=` | Copies the cloud image in as the VM disk on `local-lvm`. |
| `qm disk resize` | Grows the disk from ~3.5 GB to 32 GB. |
| `ide2 ... cloudinit` | Small drive that carries the cloud-init settings. |
| `serial0`, `vga serial0` | Cloud images expect a serial console; keeps the web Console working. |
| `--ciuser --sshkeys --ipconfig0` | Default user, SSH key and network for clones. |
| `qm template` | Freezes the VM: it can be cloned but not started. |

## Make a VM from it

1. Right-click 9000 > Clone. Pick a new ID and name, mode **Full Clone**.
2. Wait for the clone task to finish (editing too early gives "checksum mismatch"), then set a static IP under the VM's Cloud-Init tab, or:
   ```bash
   qm set <id> --ipconfig0 ip=192.168.1.<N>/24,gw=192.168.1.1
   ```
   Static IPs go **below .100**: the router hands out `.100` to `.200` by DHCP.
3. Start it, wait about a minute, then `ssh tri@192.168.1.<N>`. Login is by key only; the VM has no password.
4. The guest agent is installed by the vendor snippet. Check that the VM's Summary page shows its IP. If the first boot hangs (no ping, `qm reboot` times out), run `qm stop <id>` then `qm start <id>`.

## IP plan so far

| IP | Device |
| --- | --- |
| 192.168.1.1 | Router |
| 192.168.1.102 | Proxmox host (reserved in router) |
| 192.168.1.20 | clone-test (VM 101) |
| 192.168.1.30 | docker (VM 110) |
| 192.168.1.40 | minecraft (VM 120, planned) |
