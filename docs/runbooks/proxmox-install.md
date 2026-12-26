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

- Web UI: `https://192.168.1.102:8006`, user `root`, realm Linux PAM. Accept the self-signed certificate warning ([section 6](#6-trusted-certificate-for-the-web-ui) gets rid of it). The "No valid subscription" pop-up is normal.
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

## 6. Trusted certificate for the web UI

Added 26 Dec 2026. Out of the box Proxmox signs its own certificate, which browsers don't trust. With this, `https://pve.home.tritruong.com:8006` opens with no warning.

Proxmox gets the certificate itself, with its built-in ACME client, instead of going through [Caddy](caddy.md). Caddy runs on VM 110, and the web UI is needed most when that VM is broken. Ownership of the name is proved with the **DNS-01** challenge: Proxmox creates a temporary TXT record through the Cloudflare API, so nothing has to reach the house from the internet.

1. **DNS record** (Cloudflare > `tritruong.com` > DNS > Add record). Without it, the `*.home` wildcard sends this name to VM 110.

   | Type | Name | IPv4 address | Proxy status |
   | --- | --- | --- | --- |
   | A | `pve.home` | `192.168.1.102` | DNS only |

2. **API token** (Cloudflare > My Profile > API Tokens > Create Token), separate from Caddy's:
   - Name: `proxmox-acme`
   - Permissions: Zone > DNS > Edit, nothing else.
   - Zone resources: only `tritruong.com`.

   Also copy the **Zone ID** from the zone's Overview page. The token is not allowed to look the zone up, so Proxmox is told which one it is.

3. **On pve**, hand the token to Proxmox through a file, so it doesn't end up in the shell history:

   ```bash
   nano /root/cf-acme.env    # two lines: CF_Token=<token> and CF_Zone_ID=<zone id>
   pvenode acme plugin add dns cloudflare --api cf --data /root/cf-acme.env
   rm /root/cf-acme.env      # Proxmox has its own copy now
   ```

4. **Try it against staging first.** Let's Encrypt limits how many real certificates it issues; the staging server issues practice ones that browsers don't trust.

   ```bash
   pvenode acme account register staging <your-email> --directory https://acme-staging-v02.api.letsencrypt.org/directory
   pvenode config set --acme account=staging --acmedomain0 pve.home.tritruong.com,plugin=cloudflare
   pvenode acme cert order
   openssl x509 -in /etc/pve/local/pveproxy-ssl.pem -noout -issuer -subject -enddate
   ```

   The issuer contains `STAGING`. Ordering a certificate restarts the web UI, so use SSH, not the shell in the browser.

5. **Switch to the real certificate.** `--force 1` replaces the practice one.

   ```bash
   pvenode acme account register production <your-email> --directory https://acme-v02.api.letsencrypt.org/directory
   pvenode config set --acme account=production
   pvenode acme cert order --force 1
   ```

6. **Check:** the new name opens with no warning, a VM's Console works, and the Tailscale address still opens.

**The token** is stored in `/etc/pve/priv/acme/plugins.cfg`, readable by root, encoded but not encrypted. `pvenode acme plugin list` and `plugin config` can print it, so don't paste their output anywhere. The nightly backups cover the VMs, not this file: after a reinstall, create a new token.

**Renewal** is automatic: a daily job (`pve-daily-update.service`) renews once fewer than 30 days are left. If that fails, the [Uptime Kuma](uptime-kuma.md) `Proxmox` monitor warns on Telegram 21 days before expiry. To see why, run `pvenode acme cert order --force 1` and read the output.

**Limits:**

- The name works at home only. Away from home Tailscale routes only `192.168.1.30`, so use the [Tailscale address](tailscale.md#trusted-https-for-the-web-ui).
- `https://192.168.1.102:8006` still works if DNS is down, with a warning, because the certificate is for the name.
- Public certificate logs show `pve.home.tritruong.com`. That gives no access from outside.
