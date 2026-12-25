# Runbook: Docker VM (VM 110)

How the `docker` VM was built on 12 Dec 2026. It runs my own apps as containers: Jellyfin, the dashboard, Uptime Kuma, Caddy and [Lived In](lived-in.md). Minecraft gets its own VM (120) so friends can be given access to that machine only.

## Why one VM with containers

A container is an app packed with its own files and libraries, sharing the VM's Linux kernel. Containers start in seconds and use far less RAM than a VM each. Docker Compose describes the apps in YAML files kept in `compose/`, so the apps can be rebuilt from git.

## Create the VM (on the Proxmox host, as root)

```bash
qm clone 9000 110 --name docker --full
qm set 110 --cores 4 --memory 8192 --balloon 0 --onboot 1 --cpu host
qm set 110 --ipconfig0 ip=192.168.1.30/24,gw=192.168.1.1
qm resize 110 scsi0 +60G
qm start 110
```

| Setting | Why |
| --- | --- |
| `--full` | Full clone: its own complete disk, independent of the template. A linked clone would break if template 9000 were deleted. |
| 4 cores, 8 GB | Enough for Jellyfin and the small apps, leaving room for Proxmox and the Minecraft VM. |
| `--balloon 0` | Fixed RAM; the VM keeps all of it. |
| `+60G` | About 90 GB total for images and app data. Media will live on separate storage. |
| `--onboot 1` | Starts again after a power cut. |
| `--cpu host` | Shows the VM the real processor. Added 26 Dec 2026: without it Proxmox uses `kvm64`, a very old model, and some programs refuse to run. Rules out live migration to a server with a different processor. On an existing VM it needs a full shutdown and start, not a reboot. |

Check from the PC: `ssh tri@192.168.1.30` at home (away from home over Tailscale: `ssh -J root@pve tri@192.168.1.30`), then `df -h /`.

## Install Docker Engine (inside the VM)

From Docker's own apt repo, not Ubuntu's `docker.io`, which lags behind and lacks the Compose plugin.

```bash
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources <<EOT
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOT
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker tri
exit                          # log out: group changes only apply to new logins
```

SSH back in, then test: `docker run --rm hello-world` and `docker compose version`. If you get `permission denied ... docker.sock`, you're still in the old login session: `exit` and SSH in again.

The `docker` group is effectively root (anyone in it can mount the whole disk into a container). Only my own account is in it.

## Troubleshooting

- **No route to host / ping fails after first start:** the first boot hung. `qm stop 110 && qm start 110`.
- **`qm reboot` times out:** the guest agent is not running. Fixed in the template on 12 Dec; see [vm-template.md](vm-template.md).
