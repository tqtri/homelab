# Runbook: Homepage dashboard

Homepage is one start page with links to everything in the lab. It runs on the docker VM (110) from [`compose/homepage/compose.yaml`](../../compose/homepage/compose.yaml). Set up on 25 Dec 2026.

## Deploy (on VM 110)

```bash
cd ~/homelab && git pull
cd compose/homepage && docker compose up -d
```

Web UI: `https://homepage.home.tritruong.com` (through [Caddy](caddy.md)), or directly `http://192.168.1.30:3000`. Only the addresses in `HOMEPAGE_ALLOWED_HOSTS` (compose.yaml) may be used to open it, so a new address has to be added there.

## Configuration

Everything is in [`compose/homepage/config`](../../compose/homepage/config), kept in git. The tiles are in `services.yaml`. Homepage's logs go to `config/logs/`, which git ignores, so there is nothing on the VM to back up.

To change the page, edit on the PC, commit and push, then on VM 110:

```bash
cd ~/homelab && git pull
```

Refresh the page. If the change doesn't show, run `docker restart homepage`.

The green/red dot on a tile comes from `siteMonitor`. The Minecraft tile has none on purpose: frequent checks would keep waking the auto-paused server. Alerts are handled by [Uptime Kuma](uptime-kuma.md), not by this page.

## Check that it works

From the PC:

```bash
curl http://192.168.1.30:3000/api/healthcheck     # expected: up
```

## Update

```bash
# change the image tag in compose.yaml, commit and push from the PC, then on VM 110:
cd ~/homelab && git pull && cd compose/homepage && docker compose up -d
```
