# Runbook: install Proxmox VE on the M80q

How the host was installed on 12 Dec 2026. Follow this to reinstall from scratch.

## What you need

- Proxmox VE ISO from https://www.proxmox.com/en/downloads (installed: 9.3)
- A USB stick (it gets erased) and Rufus on a Windows PC
- A monitor and keyboard for the box, only during the install
- Ethernet from the box to the router

## 1. Make the USB installer

1. Open Rufus, select the USB stick and the ISO, click Start.
2. When asked, pick **Write in DD Image mode**. ISO mode does not boot properly.

## 2. Install

1. Plug in Ethernet and the USB stick, power on, press **F12** and boot the USB stick.
2. Pick "Install Proxmox VE (Graphical)".
3. Settings:

| Screen | Value | Why |
| --- | --- | --- |
| Target disk | 512 GB NVMe, filesystem ext4 (default) | ZFS gains little on a single disk and uses more RAM |
| Location | Vietnam, Asia/Ho_Chi_Minh, U.S. keyboard | |
| Root password / email | Password in password manager; real email | Proxmox sends alerts to that email |
| Management interface | `nic0` (Intel I219-LM) | Proxmox 9 names ports `nic0`, `nic1`...; `nic1` is Wi-Fi |
| Hostname | `pve.home.arpa` | `home.arpa` is the reserved name for home networks (RFC 8375); the router's suggested `dsldevice.lan` is not |
| IP | `192.168.1.102/24` | Static, so the address never changes |
| Gateway / DNS | `192.168.1.1` (the router) | |

4. Install, remove the USB stick when it reboots. The console shows `https://192.168.1.102:8006/`.

## 3. Connect from the PC

- Web UI: `https://192.168.1.102:8006`, user `root`, realm Linux PAM. Accept the self-signed certificate warning. The "No valid subscription" pop-up is normal.
- SSH: `ssh root@192.168.1.102`

## 4. Switch to the free update repos and update

Out of the box Proxmox uses the paid enterprise repos, which fail without a subscription.

```bash
cd /etc/apt/sources.list.d
mv pve-enterprise.sources pve-enterprise.sources.disabled
mv ceph.sources ceph.sources.disabled
cat > proxmox.sources <<'EOF'
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF
apt update && apt full-upgrade -y
reboot
```

Ceph (storage spread over several servers) is not used, so its repo stays off.

## 5. Reserve the IP in the router

`192.168.1.102` is inside the router's DHCP pool (`.100` to `.200`), so reserve it for the box or the router may hand it to another device.

1. Router admin page (`192.168.1.1`) > Network > LAN > Static DHCP Entry.
2. MAC: the box's `nic0` MAC (shown in the installer and in Status > Home Networking), typed with dashes (`xx-xx-xx-xx-xx-xx`). Colons are rejected.
3. IP: `192.168.1.102`, then Assign IP.
