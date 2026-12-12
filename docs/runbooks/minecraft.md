# Runbook: Minecraft server (Cobbleverse)

The modded Minecraft server runs on its own VM, `minecraft` (VM 120, 192.168.1.40), from [`compose/minecraft/compose.yaml`](../../compose/minecraft/compose.yaml), using the [itzg/minecraft-server](https://docker-minecraft-server.readthedocs.io) image. First started 12 Dec 2026.

## Why its own VM

Friends will join over Tailscale. Sharing only this machine with them means they can never reach Jellyfin, Proxmox or anything else. A crash or memory leak in the modpack also can't take other apps down.

## What runs

- **Modpack:** Cobbleverse 1.8.1 from Modrinth, installed by the image (`TYPE: MODRINTH`). Pinned: clients must run the exact same pack version.
- **Java 21.** Cobblemon needs it. The pack's `c2me-opts-natives-math` needs Java 25, so it is left out with `MODRINTH_EXCLUDE_FILES` (it was removed on the old AMP server too).
- **Extra mods:** the `.jar` files in `/srv/minecraft/extra-mods` (copied from `D:\mc-migrate\extra-mods` on my PC). The image copies them into `/data/mods`. Only mods added *on top of* the pack go here: a pack mod in both places makes the server refuse to start.

| Path on VM | In container | Notes |
| --- | --- | --- |
| `/srv/minecraft/data` | `/data` | World, configs, `server.properties`, whitelist, ops. **Back this up.** |
| `/srv/minecraft/extra-mods` | `/mods` (read-only) | My extra mods. |

## Create the VM (Proxmox host)

```bash
qm clone 9000 120 --name minecraft --full
qm set 120 --cores 4 --memory 10240 --balloon 0 --onboot 1
qm set 120 --ipconfig0 ip=192.168.1.40/24,gw=192.168.1.1
qm resize 120 scsi0 +30G
qm start 120
```

Set `ipconfig0` **before** the first start. If the VM comes up on a `.1xx` address, it fell back to DHCP: run the `ipconfig0` line again and `qm reboot 120`. Then install Docker: [docker-vm.md](docker-vm.md).

## Deploy (VM 120)

Create the folders yourself, owned by `tri`, **before** the first `docker compose up`. If a bind-mount folder is missing, Docker creates it as `root`, and then copying files in fails with "Permission denied".

```bash
sudo mkdir -p /srv/minecraft/data
sudo chown -R tri:tri /srv/minecraft
# from the PC (PowerShell):
#   scp -r D:\mc-migrate\extra-mods tri@192.168.1.40:/srv/minecraft/
# At home, copy straight to the VM. Going through -J root@pve sends the files over Tailscale and is very slow.
git clone https://github.com/tqtri/homelab.git ~/homelab
cd ~/homelab/compose/minecraft && docker compose up -d
docker logs -f mc        # wait for: Done (...)! For help, type "help"   (Ctrl+C stops watching only)
```

The first start downloads the whole pack and takes a few minutes. "Can't keep up!" warnings during the first world generation are normal.

## Day to day (VM 120, in `~/homelab/compose/minecraft`)

| Task | Command |
| --- | --- |
| Stop (saves the world, stays off after reboots) | `docker compose stop` |
| Start again | `docker compose start` |
| Live log | `docker logs -f mc` |
| Run a console command | `docker exec mc rcon-cli <command>`, e.g. `list`, `op <name>` |
| CPU and RAM | `docker stats --no-stream mc` |

## Change mods or folders safely

Stop the container first: `docker compose down`. While it runs (or crash-loops with `restart: unless-stopped`), Docker recreates any deleted bind-mount folder as `root`.

To swap the extra mods: `docker compose down`, `sudo rm -r /srv/minecraft/extra-mods`, copy the folder again from the PC, `docker compose up -d`. A jar removed from `extra-mods` is not removed from `/srv/minecraft/data/mods` automatically: delete it there too.

## Troubleshooting

- **"Incompatible mods found!"**: Fabric lists what is missing under "More details". Usually a library mod (athena, fusion, ...) that the extras need: add its jar to `extra-mods`.
- **"requires version 25 or later of ... (java)"**: a mod needs newer Java than Cobblemon allows. Add it to `MODRINTH_EXCLUDE_FILES` and delete its jar from `/srv/minecraft/data/mods`.

## Moving a world in (done 13 Dec 2026, from the old AMP server)

1. Stop the old server so the world is saved and not changing.
2. From the old server folder, collect into one folder on the PC: `world`, `config`, `datapacks` (global datapacks), `legendary-monuments-data` (mod progress), `server.properties`, `whitelist.json`, `ops.json`, `banned-*.json`, `usercache.json`, `server-icon.png`. Skip what the image installs or regenerates: `mods`, `libraries`, `versions`, `.fabric`, `defaultconfigs`, `resourcepacks`, `showdown`, `cache`, `logs`.
3. Check `level-name=world` and `server-port=25565` in `server.properties`.
4. Pack it into one file and copy it straight to the VM (thousands of small files over scp, or through Tailscale, take hours):
   ```powershell
   tar -czf D:\mc-migrate\server.tgz -C D:\mc-migrate\server .
   scp D:\mc-migrate\server.tgz tri@192.168.1.40:/srv/minecraft/
   ```
5. On the VM: `docker compose down`, move the old `world` and `config` aside, then
   `tar -xzf /srv/minecraft/server.tgz -C /srv/minecraft/data`, `docker compose up -d`.

## Friends' access over Tailscale (replaces Radmin VPN, 13 Dec 2026)

Home internet is behind CGNAT, so nothing can be port-forwarded. Instead VM 120 runs Tailscale as its own machine, and that one machine is **shared** with friends. They see only this VM, not Proxmox, Jellyfin or my other devices.

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up --hostname=minecraft
tailscale ip -4          # the 100.x address friends connect to (not kept in this repo)
```

Admin console > Machines > `minecraft`:
- **Disable key expiry**, or the server drops off Tailscale after about 6 months.
- **Share…** creates one invite link per friend. The same dialog shows who accepted and revokes access.

Friends: install Tailscale, sign in with their own free account, open the invite link, then add the server `<100.x address>` in Minecraft.

`tailscale status` on the VM lists the devices it can see; `direct` is better than `relay` for ping.
