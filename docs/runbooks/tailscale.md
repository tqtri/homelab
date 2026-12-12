# Runbook: remote access with Tailscale

Set up on 12 Dec 2026. Gives access to the Proxmox host from anywhere, despite the ISP's CGNAT.

## Why Tailscale

The home connection is behind carrier-grade NAT: the router has no public IPv4 address, so port forwarding is impossible. Tailscale is a WireGuard-based mesh VPN. Every device dials out to Tailscale's coordination server, which CGNAT allows, and then devices connect to each other directly and encrypted. Each device gets a `100.x.y.z` address on the private network (the tailnet). No ports are opened at home.

## Setup

1. Create an account at https://tailscale.com (free personal plan). Install the client on the PC and phone and sign in.
2. On the Proxmox host:
   ```bash
   curl -fsSL https://tailscale.com/install.sh | sh   # adds Tailscale's apt repo and installs it
   tailscale up                                      # prints a login link; approve the device
   tailscale ip -4                                   # shows the host's 100.x address
   ```
3. Admin console > Machines > `pve` > **Disable key expiry**. Otherwise the server's login expires after 180 days and remote access is lost.

## Trusted HTTPS for the web UI

Phones (iOS especially) may refuse Proxmox's self-signed certificate with no way to continue. Tailscale Serve fixes this with a real Let's Encrypt certificate:

1. Admin console > DNS: MagicDNS on, then **Enable HTTPS**.
2. On the host:
   ```bash
   tailscale serve --bg https+insecure://localhost:8006
   ```
3. Open `https://pve.<tailnet>.ts.net` from any tailnet device.

`https+insecure` skips checking Proxmox's own certificate on the local hop, which never leaves the box. `--bg` keeps the config across reboots. The service is reachable only from the tailnet. Trusted certificates are published in public Certificate Transparency logs, so the tailnet name is public, but that grants no access.

## Reaching VMs from outside

Only the host is on the tailnet. To SSH to a VM from outside, jump through the host:

```bash
ssh -J root@pve tri@192.168.1.20
```

## Check it works

From a phone on mobile data (Wi-Fi off), with Tailscale connected, open the `ts.net` address and see the Proxmox login page.
