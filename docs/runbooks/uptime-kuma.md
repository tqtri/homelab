# Runbook: Uptime Kuma with Telegram alerts

Uptime Kuma checks that services are up and sends a Telegram message when one goes down or comes back. It runs on the docker VM (110) from [`compose/uptime-kuma/compose.yaml`](../../compose/uptime-kuma/compose.yaml). Set up and tested on 25 Dec 2026.

## Deploy (on VM 110)

```bash
cd ~/homelab && git pull
cd compose/uptime-kuma && docker compose up -d
```

Open `http://192.168.1.30:3001` **straight away**: the first visitor creates the admin account. If asked which database to use, choose SQLite (one file, no database server to run). The password goes in the password manager.

| Path on VM | In container | Notes |
| --- | --- | --- |
| `/srv/uptime-kuma` | `/app/data` | Monitors, history, login, bot token. **Back this up.** |

## Telegram alerts

Kuma connects out to Telegram and Telegram delivers the message to the phone, so this works behind CGNAT with no port forwarding.

1. In Telegram, open **@BotFather** (blue tick), send `/newbot`, name it `Homelab Alerts` and pick a username ending in `bot`.
2. Open the new bot, press **Start** and send it a message. A bot can't message you until you have messaged it.
3. In Kuma: **Settings > Notifications > Setup Notification**, type Telegram. Paste the bot token, click **Auto Get** for the chat ID, then **Test**.
4. Turn on **Default enabled** so new monitors use it, and save.

The token is the bot's password: it is typed only into Kuma and never goes in git. If it leaks, send `/revoke` to @BotFather and paste the new token into Kuma.

## Monitors

| Name | Type | Address | Interval | Retries | Retry interval |
| --- | --- | --- | --- | --- | --- |
| Proxmox | HTTP(s) | `https://pve.home.tritruong.com:8006` | 60 s | 2 | 60 s |
| Jellyfin | HTTP(s) | `http://192.168.1.30:8096` | 60 s | 2 | 60 s |
| Homepage | HTTP(s) | `http://192.168.1.30:3000` | 60 s | 2 | 60 s |
| Minecraft | TCP Port | `192.168.1.40`, port `25565` | 2 h | 1 | 60 s |
| Caddy | HTTP(s) | `https://uptime.home.tritruong.com` | 60 s | 2 | 60 s |
| Backup Minecraft | Push | reported by the backup itself | 90000 s (25 h) | | |
| Backup Docker VM | Push | reported by the backup itself | 90000 s (25 h) | | |

- The Caddy monitor checks the HTTPS front door (DNS, Caddy, certificate). It points at Kuma's own name, so if it alone goes down, the problem is in front of the apps. It has certificate expiry notification on.

- Proxmox has [its own Let's Encrypt certificate](proxmox-install.md#6-trusted-certificate-for-the-web-ui), so **Ignore TLS/SSL errors** is off and certificate expiry notification is on. (The expiry box is greyed out while TLS errors are ignored.)
- Minecraft is checked rarely because every check wakes the auto-paused server. The price: an outage can go unnoticed for about 2 hours.
- An alert is sent only when a monitor changes between up and down. **Retries** are the extra failed checks needed before it counts as down. To get reminders while something stays down, set **Resend Notification if Down X times consecutively** (0 = never).

## Test the alerts

On VM 110:

```bash
docker stop homepage     # Down message after about 3 minutes
docker start homepage    # then an Up message
```

## What this does not catch

- **VM 110 or the Proxmox host dying:** Kuma dies with it, so no message is sent. The same goes for a power or internet outage at home. To be fixed in Part 3.
- A frozen Minecraft game whose port still accepts connections.

## Update

The image tag `2` follows the newest 2.x release. On VM 110:

```bash
cd ~/homelab/compose/uptime-kuma && docker compose pull && docker compose up -d
```

The container is replaced; everything in `/srv/uptime-kuma` stays. It is also inside the nightly Proxmox backup of VM 110. Its data also goes to S3 every night, and restoring it was tested on 26 Dec 2026: see [app-backups.md](app-backups.md).
