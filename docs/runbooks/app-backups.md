# Runbook: app data backups to S3 with restic

Set up on 26 Dec 2026. The [nightly Proxmox backups](backups.md) sit on the same NVMe as the VMs, so a dead disk loses both. They also save whole VMs, which makes getting one app's data back awkward. These backups go off-site and hold only the data that can't be rebuilt from this repo.

**restic** encrypts the files on the VM, uploads only what changed, and keeps dated versions called snapshots. The storage (a private S3 bucket in Singapore) only ever sees encrypted data.

| | Docker VM (110) | Minecraft VM (120) |
| --- | --- | --- |
| When (Vietnam time) | 05:00 | 04:30 |
| What | `/srv/jellyfin/config`, `/srv/uptime-kuma`, `/srv/caddy`, `/srv/lived-in`, the `.env` files of Caddy and Lived In | `/srv/minecraft/data`, `/srv/minecraft/extra-mods` |
| Runs as | [`backup.sh`](../../scripts/docker-vm-backup/backup.sh), started by a systemd timer | [`backup` container](../../compose/minecraft/compose.yaml) (itzg/mc-backup) |
| How files stay still | Stops Kuma, Jellyfin and Lived In for the copy | Turns saving off, then on again. The game keeps running |
| First backup | 171 MB | 6.5 GB, 4.7 GB stored, 81 seconds |

Both keep 7 daily and 4 weekly snapshots, run `restic check`, and report to an Uptime Kuma push monitor. The Docker VM goes last because its script stops Kuma, which the Minecraft backup reports to.

## Why files must stay still

restic reads files one after another. If an app writes during the copy, the backup can hold a database and a log that don't match. A Proxmox snapshot shows the whole disk at one instant, so it has much less of this problem.

## Secrets

| Where | What |
| --- | --- |
| Password manager | Both restic passwords and both S3 access keys |
| `/etc/restic/password` on each VM | That VM's restic password (root only) |
| `/etc/restic/env` on each VM | S3 key, repository address; on the Docker VM also `KUMA_PUSH_URL` (root only) |
| `compose/minecraft/.env` on VM 120 | The same S3 settings plus `KUMA_PUSH_URL`, for the container |

**Without the restic password the backups can't be opened, by anyone.** That is why a copy lives outside the homelab.

## AWS side

- One bucket per VM, with Block Public Access and versioning on.
- One IAM user per VM, whose key reaches only its own bucket. A break-in on the Minecraft VM, which friends can reach, can't touch the other backups.
- The keys can delete files but not old **versions** of files. If a VM is taken over and its backups are deleted, they can be recovered from the AWS console for 30 days. A lifecycle rule then removes old versions, which keeps the cost down.
- A budget alert at US$2 a month. Expected cost: about US$0.20 to 0.70.

## Set up a VM

1. `sudo apt install restic`, then create `/etc/restic` (mode 700) with `password` and `env` (mode 600). `env` holds:

   ```
   AWS_ACCESS_KEY_ID=
   AWS_SECRET_ACCESS_KEY=
   AWS_DEFAULT_REGION=ap-southeast-1
   RESTIC_REPOSITORY=s3:s3.ap-southeast-1.amazonaws.com/BUCKET-NAME
   RESTIC_PASSWORD_FILE=/etc/restic/password
   KUMA_PUSH_URL=http://192.168.1.30:3001/api/push/TOKEN
   ```

2. New bucket only: `sudo bash -c 'set -a; . /etc/restic/env; restic init'`
3. Docker VM:

   ```bash
   cd ~/homelab/scripts/docker-vm-backup
   sudo systemctl link "$PWD/docker-vm-backup.service"
   sudo systemctl enable --now "$PWD/docker-vm-backup.timer"
   systemctl list-timers docker-vm-backup.timer      # shows the next run
   ```

   Minecraft VM: in `compose/minecraft`, copy `.env.example` to `.env`, fill it in, `chmod 600 .env`, then `docker compose up -d backup`.

## Run a backup now

```bash
sudo systemctl start docker-vm-backup.service    # Docker VM
docker exec mc-backup backup now                 # Minecraft VM
```

## When an alert arrives

Kuma alerts when a backup reports a failure, and when no report arrives for 25 hours (heartbeat interval 90000 seconds). The second case covers a VM that is off. It also covers a Minecraft backup that can't open the repository or reach the server, because the container then quits without reporting.

```bash
journalctl -u docker-vm-backup.service -n 50     # Docker VM
docker logs --tail 50 mc-backup                  # Minecraft VM
```

If VM 110 reboots in the middle of its backup, the stopped apps stay stopped, Kuma included, so no alert arrives. Start them with `docker start jellyfin lived-in uptime-kuma`.

## Restore

List the snapshots (Docker VM; on the Minecraft VM use `docker exec mc-backup restic snapshots`):

```bash
sudo bash -c 'set -a; . /etc/restic/env; restic snapshots'
```

Restore into a separate folder first and look at it. This never touches live data. Unsetting the password file makes restic ask for the password, so the copy in the password manager gets tested too:

```bash
sudo mkdir -m 700 /srv/restore-test
sudo bash -c 'set -a; . /etc/restic/env; unset RESTIC_PASSWORD_FILE; restic restore latest --target /srv/restore-test --include /srv/uptime-kuma'
```

To put it back for real, stop the app, move its current folder aside, move the restored one into its place, and start the app.

In the Minecraft backups the paths are the container's: `/data` and `/extra-mods`, not `/srv/minecraft/...`.

## Tests (26 Dec 2026)

- **Restore of Uptime Kuma: passed.** Restored as above, then opened as a second Kuma on port 3002. Monitors and history were all there.

  ```bash
  docker run -d --rm --name kuma-restore -p 3002:3001 \
    -v /srv/restore-test/srv/uptime-kuma:/app/data louislam/uptime-kuma:2
  docker stop kuma-restore && sudo rm -r /srv/restore-test     # clean up
  ```

- **Failure alert: passed.** With `/etc/restic/password` renamed, the Docker VM backup failed and Telegram said so. After renaming it back, the next run reported Up.
- **Minecraft, paused and awake: both backed up.** Awake, the log showed `save-off`, `save-all flush`, the copy, then `save-on`.
- **Not tested:** restoring the Minecraft world, Jellyfin, Caddy or Lived In. Also unknown: whether `save-off` holds back Cobblemon's own saving of Pokémon data, which matters only if someone plays during the backup.
