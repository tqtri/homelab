# Runbook: VM backups and restore

Set up and tested on 12 Dec 2026. Retention lowered on 25 Dec 2026 after [`local` filled up and backups failed](../incidents/2026-12-25-backups-failed-disk-full.md).

## Snapshots vs backups

- **Snapshot:** an undo point inside the VM's disk on the same NVMe. Good before experiments; useless if the disk dies.
- **Backup (vzdump):** a full copy of a VM in one compressed file (`vzdump-qemu-<id>-<date>.vma.zst`) that can be stored anywhere and restored even if the VM is deleted.

## Current state and the 3-2-1 rule

The 3-2-1 rule: 3 copies, on 2 kinds of storage, 1 off-site. These backups go to `local` on the same NVMe as the VMs. They cover mistakes (deleted VM, bad update) but **not** disk failure, theft or fire. Since 26 Dec 2026 the app data also goes to AWS S3 every night: see [app-backups.md](app-backups.md). Whole VMs are not copied off-site; they are rebuilt from this repo.

## Nightly job

Datacenter > Backup > Add:

| Setting | Value | Why |
| --- | --- | --- |
| Storage | local | Only storage available for now |
| Schedule | `03:00` | Every night at 3 AM. The field accepts any calendar event, the dropdown only shows examples |
| Selection | All | New VMs are included automatically |
| Mode | Snapshot | Backs up while the VM runs |
| Compression | ZSTD | Fast and small |
| Retention | keep-daily 3, keep-weekly 2 | At most 5 backups per VM, so about two weeks of history. See [Disk space](#disk-space) |

Equivalent command (what the job runs):

```bash
vzdump --all 1 --mode snapshot --compress zstd --storage local --prune-backups 'keep-daily=3,keep-weekly=2'
```

## Disk space

Every backup is a full copy, so the space needed is roughly the size of one night times the number of copies. On 20 Dec 2026:

| VM | One backup |
| --- | --- |
| 101 clone-test | 1.4 GB |
| 110 docker | 3.1 GB |
| 120 minecraft | 6.8 GB |
| 9000 template | 0.7 GB |
| **One night** | **about 12 GB** |

`local` is 94 GB and about 9 GB of that is not backups. 5 copies are about 60 GB, and about 72 GB while a sixth is being written before the oldest is pruned. That leaves little more than 10 GB spare, so check again when a VM grows or a new one is added:

```bash
df -h /var/lib/vz             # how full the disk is
ls -lh /var/lib/vz/dump       # which backups exist, sizes and dates
```

## When a backup fails

1. Read the job log: the error is near the end of each VM's section.
2. In the Proxmox shell, run the two commands above. A full disk showed up as `vma_queue_write: write error - Broken pipe`.
3. If the disk is full, delete the oldest dates first. List them, check the list, then delete with the same pattern. This cannot be undone:

   ```bash
   ls -lh /var/lib/vz/dump/vzdump-qemu-*-2026_12_13-*     # change the date
   rm /var/lib/vz/dump/vzdump-qemu-*-2026_12_13-*
   ```

4. Datacenter > Backup > select the job > **Run now**, and check that every VM shows OK.

## Notifications

Proxmox emails job results to the address given at install. Out of the box it sends mail straight from the home connection, which Gmail rejects (`550-5.7.1 The IP you're using to send mail is not authorized`, seen with `journalctl | grep postfix`). Fix: send through a Gmail account.

1. Google account: enable 2-Step Verification, create an App Password for Proxmox.
2. Datacenter > Notifications > Add > SMTP: name `gmail-smtp`, server `smtp.gmail.com`, STARTTLS, port 587, Gmail address as username and From, App Password, recipient `root@pam`. Click Test.
3. Edit `default-matcher` so its target is `gmail-smtp`.

The App Password lives only in Proxmox, never in this repo.

### Email layout

The stock backup email shows every detail and the full log. Our own templates make it readable at a glance on a phone:

- Success: subject `Homelab Backup OK`, a green banner, one row per VM (status, time, size) and the totals. No log.
- Failure: subject `Homelab Backup FAILED: <VM names>`, a red banner and the same table, then the full log. The log stays because it is the only place that says why a VM failed.

Proxmox builds the email from template files. A file in `/etc/pve/notification-templates/default/` overrides the stock one with the same name in `/usr/share/pve-manager/templates/default/`. Don't edit the stock files: package updates replace them. Our overrides are in [`proxmox/notification-templates/`](../../proxmox/notification-templates/).

Install or update, from the repo root on the PC:

```bash
ssh root@192.168.1.102 "mkdir -p /etc/pve/notification-templates/default"
scp proxmox/notification-templates/vzdump-subject.txt.hbs proxmox/notification-templates/vzdump-body.html.hbs proxmox/notification-templates/vzdump-body.txt.hbs root@192.168.1.102:/etc/pve/notification-templates/default/
```

If a template has a mistake or a wrong filename, Proxmox silently uses another one. An email without the banner means ours was not used, so test after every change. In the Proxmox shell, back up only the small template VM, without pruning (`--remove 0`):

```bash
# success email
vzdump 9000 --storage local --mode snapshot --compress zstd --remove 0

# failure email: a hook script that exits 1 when the backup starts, so no backup data is written
printf '#!/bin/sh\n[ "$1" = "backup-start" ] && exit 1\nexit 0\n' > /root/fail-hook.sh
chmod +x /root/fail-hook.sh
vzdump 9000 --storage local --mode snapshot --compress zstd --remove 0 --script /root/fail-hook.sh
rm /root/fail-hook.sh
```

To go back to the stock email, delete the overrides:

```bash
rm /etc/pve/notification-templates/default/vzdump-*.hbs
```

In Gmail, two filters keep these out of the way: subject `"Homelab Backup OK"` gets the label `Homelab` and skips the inbox; subject `"Homelab Backup FAILED"` gets the label but stays in the inbox.

## Restore test (done 12 Dec 2026)

1. In VM 101, write a marker file: `echo "if you can read this, the restore worked" > ~/proof.txt`
2. Back up VM 101 (Backup > Backup now). Result: 1.44 GB for a 32 GB disk.
3. Delete the VM: More > Remove, tick "Destroy unreferenced disks".
4. Restore: local > Backups > select the file > Restore, VM ID 101, storage local-lvm, start after restore.
5. `ssh tri@192.168.1.20` and `cat ~/proof.txt` showed the marker. Restore works.

Expected side effect: SSH warns `REMOTE HOST IDENTIFICATION HAS CHANGED`, because cloud-init generated new host keys when the restored VM booted. Since the change is expected, clear the old key with `ssh-keygen -R 192.168.1.20`. Never do this for a warning you did not expect.
