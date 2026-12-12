# Runbook: VM backups and restore

Set up and tested on 12 Dec 2026.

## Snapshots vs backups

- **Snapshot:** an undo point inside the VM's disk on the same NVMe. Good before experiments; useless if the disk dies.
- **Backup (vzdump):** a full copy of a VM in one compressed file (`vzdump-qemu-<id>-<date>.vma.zst`) that can be stored anywhere and restored even if the VM is deleted.

## Current state and the 3-2-1 gap

The 3-2-1 rule: 3 copies, on 2 kinds of storage, 1 off-site. Today backups go to `local` on the same NVMe as the VMs. This covers mistakes (deleted VM, bad update) but **not** disk failure, theft or fire. Off-site copies to AWS S3 come in Part 5.

## Nightly job

Datacenter > Backup > Add:

| Setting | Value | Why |
| --- | --- | --- |
| Storage | local | Only storage available for now |
| Schedule | `03:00` | Every night at 3 AM. The field accepts any calendar event, the dropdown only shows examples |
| Selection | All | New VMs are included automatically |
| Mode | Snapshot | Backs up while the VM runs |
| Compression | ZSTD | Fast and small |
| Retention | keep-daily 7, keep-weekly 4 | A week of nightlies plus a month of weeklies; older ones are pruned |

Equivalent command (what the job runs):

```bash
vzdump --all 1 --mode snapshot --compress zstd --storage local --prune-backups 'keep-daily=7,keep-weekly=4'
```

## Notifications

Proxmox emails job results to the address given at install. Out of the box it sends mail straight from the home connection, which Gmail rejects (`550-5.7.1 The IP you're using to send mail is not authorized`, seen with `journalctl | grep postfix`). Fix: send through a Gmail account.

1. Google account: enable 2-Step Verification, create an App Password for Proxmox.
2. Datacenter > Notifications > Add > SMTP: name `gmail-smtp`, server `smtp.gmail.com`, STARTTLS, port 587, Gmail address as username and From, App Password, recipient `root@pam`. Click Test.
3. Edit `default-matcher` so its target is `gmail-smtp`.

The App Password lives only in Proxmox, never in this repo.

## Restore test (done 12 Dec 2026)

1. In VM 101, write a marker file: `echo "if you can read this, the restore worked" > ~/proof.txt`
2. Back up VM 101 (Backup > Backup now). Result: 1.44 GB for a 32 GB disk.
3. Delete the VM: More > Remove, tick "Destroy unreferenced disks".
4. Restore: local > Backups > select the file > Restore, VM ID 101, storage local-lvm, start after restore.
5. `ssh tri@192.168.1.20` and `cat ~/proof.txt` showed the marker. Restore works.

Expected side effect: SSH warns `REMOTE HOST IDENTIFICATION HAS CHANGED`, because cloud-init generated new host keys when the restored VM booted. Since the change is expected, clear the old key with `ssh-keygen -R 192.168.1.20`. Never do this for a warning you did not expect.
