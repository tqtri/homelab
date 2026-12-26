# Runbook: Lived In (a private copy for one person)

Lived In is my own web app. This copy runs on the docker VM (110) so that one person can try it from their phone and laptop, away from my home. Set up on 26 Dec 2026 from [`compose/lived-in/`](../../compose/lived-in).

## How it works

```
their device (Tailscale) -> "lived-in" machine (Tailscale container) -> app on 127.0.0.1:3000 -> /srv/lived-in/data
```

- **No sign-in in the app:** whoever can reach it can use it and see everything in it. Tailscale is the only lock, so there are no published ports, no Caddy name and never `tailscale funnel`.
- **Its own Tailscale machine:** the `tailscale` container joins the tailnet as `lived-in`, separate from the VM. Sharing that machine gives access to this app only, not to Jellyfin or the other apps on the same VM.
- **Shared network:** `network_mode: service:tailscale` puts the app in the Tailscale container's network. They share one `127.0.0.1`, so Tailscale reaches the app and nothing else does.
- **HTTPS:** Tailscale Serve gets the certificate and passes requests on ([`serve.json`](../../compose/lived-in/serve/serve.json)).
- **One copy per person:** the app has no accounts, so a second person needs a second copy with its own data and Tailscale machine.

## Set up from scratch

The app's repo is private. Its `Dockerfile` is there, and the VM builds the image from the source.

1. **Send the source** (PC, in the app's repo). `git archive` packs only committed files, so my own data can't go along:
   ```powershell
   git -c core.autocrlf=false archive -o $env:TEMP\lived-in.tar HEAD
   scp $env:TEMP\lived-in.tar tri@192.168.1.30:
   ```
2. **Prepare the VM:**
   ```bash
   mkdir ~/lived-in && tar -xf ~/lived-in.tar -C ~/lived-in
   sudo mkdir -p /srv/lived-in/data
   sudo chown 1000:1000 /srv/lived-in/data    # the container's "node" user
   cd ~/homelab && git pull && cd compose/lived-in
   cp .env.example .env && nano .env          # address and time zone
   ```
3. **Start and sign in:**
   ```bash
   docker compose up -d --build
   docker compose logs -f --tail 0 tailscale
   ```
   Open the newest link within a minute: until it is signed in, the container restarts about every minute and prints a new one. Then join the app to the network of the last restart:
   ```bash
   docker compose restart app
   ```
4. **Admin console > Machines > `lived-in`:** check the name is exactly that, then **Disable key expiry**, or it drops off after 180 days.

## Share it

Admin console > Machines > `lived-in` > **Share…** > copy an invite link, not reusable. Treat it like a password. The person installs Tailscale on each device, signs in with their own free account, opens the invite, then opens `https://lived-in.<tailnet>.ts.net`. The same dialog takes the access away again.

## Data

| Path on VM | Notes |
| --- | --- |
| `/srv/lived-in/data` | Everything the person puts in: database, photos, keys they add. Private to them. `models/` can be downloaded again. |
| `/srv/lived-in/tailscale` | The machine's private key. If lost, sign in again and share the new machine. |

Both are inside the nightly Proxmox backup of VM 110. They also go to S3 every night, with the app stopped for the copy: see [app-backups.md](app-backups.md). Don't copy the `.db` file while the app runs: recent changes can be missing.

## Update the app

Send the source again (step 1), then on the VM:

```bash
rm -rf ~/lived-in && mkdir ~/lived-in && tar -xf ~/lived-in.tar -C ~/lived-in   # source only, not the data
cd ~/homelab/compose/lived-in && docker compose up -d --build
```

## Check it works

- `docker compose ps`: the app is `healthy`. This only proves that the app runs, not that Tailscale reaches it, so open the page too.
- `docker compose up -d --force-recreate`: changes are still there, and Tailscale doesn't ask to sign in.
- Phone on mobile data with Tailscale off: the page must **not** load.

All passed on 26 Dec 2026, with a photo cut-out from a phone. Just after the cut-out the app used 541 MB of memory (the limit is 2 GB).

## If something is wrong

| What you see | Likely cause |
| --- | --- |
| Error 502 | The app is down, or Tailscale restarted by itself and the app is still in its old network: `docker compose restart app`. |
| Error 403 | The address isn't in `LIVED_IN_ADDRESSES` in `.env`. |
| Build fails with "Unsupported CPU ... require v2 microarchitecture" | The VM's processor type isn't set. See [Docker VM](docker-vm.md#create-the-vm-on-the-proxmox-host-as-root). |
| App keeps restarting | `docker compose logs app` says why, such as a database it can't open. |
