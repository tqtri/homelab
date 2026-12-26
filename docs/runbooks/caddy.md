# Runbook: Caddy (HTTPS names for the apps)

Caddy is a reverse proxy: one front door that receives HTTPS requests and passes each one to the right app. It runs on the docker VM (110) from [`compose/caddy/`](../../compose/caddy). Set up on 25 Dec 2026.

| Address | App |
| --- | --- |
| `https://jellyfin.home.tritruong.com` | Jellyfin (port 8096) |
| `https://homepage.home.tritruong.com` | Homepage (port 3000) |
| `https://uptime.home.tritruong.com` | Uptime Kuma (port 3001) |

## How it works

- **Name:** a public DNS record sends every `*.home.tritruong.com` name to `192.168.1.30`. That is a private address, so it only works at home or through Tailscale. The one exception is `pve.home.tritruong.com`, which has its own record and [its own certificate](proxmox-install.md#6-trusted-certificate-for-the-web-ui) and doesn't go through Caddy.
- **Certificate:** Let's Encrypt asks for proof that the domain is ours. With the **DNS-01** challenge, Caddy proves it by creating a temporary TXT record through the Cloudflare API, so nothing has to reach the house from the internet. One wildcard certificate covers all the names.
- **Away from home:** `pve` passes traffic for `192.168.1.30` into the home network (see [Tailscale](tailscale.md#subnet-route-to-the-docker-vm)).

## Set up from scratch

1. **DNS record** (Cloudflare > `tritruong.com` > DNS > Add record):

   | Type | Name | IPv4 address | Proxy status |
   | --- | --- | --- | --- |
   | A | `*.home` | `192.168.1.30` | DNS only |

   Check that the zone is `tritruong.com`, not `tritruong.me`.

2. **API token** (Cloudflare > My Profile > API Tokens > Create Token), limited to what Caddy needs:
   - Permissions: Zone > Zone > Read, and Zone > DNS > Edit.
   - Zone resources: only `tritruong.com`.

   Cloudflare shows the token once.

3. **On VM 110**, put the token in `.env`. Git ignores this file; the token never goes in the repo.

   ```bash
   cd ~/homelab && git pull
   cd compose/caddy
   cp .env.example .env
   nano .env             # paste the token after CF_API_TOKEN=
   chmod 600 .env        # only my user can read it
   ```

4. **Build and start.** The stock Caddy image can't talk to Cloudflare, so the `Dockerfile` builds one with that plugin.

   ```bash
   docker compose up -d --build
   docker compose logs -f caddy     # wait for "certificate obtained successfully", then Ctrl+C
   ```

## Staging first

Let's Encrypt limits how many certificates it issues. When trying out changes to how certificates are requested, point `acme_ca` in the `Caddyfile` at the practice server, `https://acme-staging-v02.api.letsencrypt.org/directory`. Browsers warn about its certificates, which is expected. Switch back once the log shows success.

## Data

| Path on VM | In container | Notes |
| --- | --- | --- |
| `/srv/caddy/data` | `/data` | Certificates, their private keys, the Let's Encrypt account. |
| `/srv/caddy/config` | `/config` | Caddy's saved copy of its configuration. |

Keeping `/data` outside the container means recreating the container doesn't request a new certificate and use up the limit. It is inside the nightly Proxmox backup of VM 110. If it is lost, Caddy requests a new certificate.

## Change the Caddyfile

Edit on the PC, commit and push, then on VM 110:

```bash
cd ~/homelab && git pull
cd compose/caddy && docker compose up -d --force-recreate caddy
```

`--force-recreate` is needed: `git pull` replaces the file, the running container still holds the old one, and Compose sees no change in `compose.yaml`.

**Add an app:** add a `@name host name.home.tritruong.com` line and a matching `handle` block. The DNS record and the certificate already cover any single name in front of `.home`. An app that checks which address it is opened at also needs the new name (Homepage: `HOMEPAGE_ALLOWED_HOSTS`).

## Check that it works

From the PC:

```bash
nslookup jellyfin.home.tritruong.com 1.1.1.1     # expected: 192.168.1.30
curl -s -o /dev/null -w "%{http_code} %{ssl_verify_result}\n" https://jellyfin.home.tritruong.com/   # expected: 302 0 (0 = certificate trusted)
```

Uptime Kuma's `Caddy` monitor does this continuously and warns before the certificate expires. Caddy renews it by itself about a month ahead, using the same token, so **don't delete the token**.

## Update

The Caddy and plugin versions are pinned in the `Dockerfile`, and the image tag in `compose.yaml` repeats the Caddy version. Change them, commit and push, then on VM 110:

```bash
cd ~/homelab && git pull && cd compose/caddy && docker compose up -d --build
```

## If something is wrong

| What you see | Likely cause |
| --- | --- |
| Name doesn't resolve | Record missing or on the wrong zone. A "not found" answer can stay cached for up to 30 minutes. |
| Certificate errors in the log | Token wrong, expired or missing a permission. Switch to staging while fixing it, don't keep restarting. |
| Error 502 | The app behind that name is down: `docker ps`. |
| Homepage error 400 | The name is missing from `HOMEPAGE_ALLOWED_HOSTS`. |
| Works at home, not away | Tailscale off on the device, or the route isn't approved. |

**If the token leaks:** delete it in Cloudflare, create a new one, put it in `.env`, then `docker compose up -d`.

## Limits

- **Fallback:** the apps still answer directly, for example `http://192.168.1.30:8096`. Use that if Caddy or DNS is broken.
- The names are looked up in public DNS, so an internet outage at home can stop them resolving, even though the apps are on the local network.
- Public certificate logs show `*.home.tritruong.com`, and anyone can look up that it points to `192.168.1.30`. Neither gives access from outside.
