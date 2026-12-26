# Incident: nightly backups failed because the disk was full

| | |
| --- | --- |
| First failure | 20 Dec 2026, 03:00 (VM 120) |
| All VMs failing | 21 to 24 Dec 2026 |
| Fixed | 25 Dec 2026 |
| Impact | No new backups for 4 to 5 nights. No data was lost and the VMs kept running |

## What happened

The nightly job writes a full copy of every VM to `local`, about 12 GB a night. On 20 Dec the backup of VM 120 (the largest) failed. From 21 Dec every VM failed within seconds:

```
ERROR: vma_queue_write: write error - Broken pipe
```

The newest good backups were from 20 Dec, and from 19 Dec for Minecraft. Anything broken or changed after that could not have been restored.

## How I noticed

Proxmox's failure email told me.

## Cause

`df -h` showed the root filesystem, which holds `local`, at 100%: 85 GB of its 94 GB was backups. The VM disks are on `local-lvm`, which was only 8% used, so the VMs themselves were not affected.

The retention setting, 7 daily and 4 weekly, could mean up to 11 copies of about 12 GB each, far more than the disk holds. It never removed anything: the disk filled while every backup from 13 to 20 Dec was still within the limit. The numbers had not been checked against the size of the disk.

## Why it went on for several nights

I didn't have the capacity to check the emails at the time. The alert was sent, but nothing else happened until someone read it, and the backups could not recover by themselves.

## Fix

1. Deleted the backups from 13 to 17 Dec.
2. Lowered retention to 3 daily and 2 weekly. This reaches back about two weeks, which I accept.
3. Ran the job by hand: every VM was OK.

## Follow-ups

- [ ] Check that the scheduled 03:00 run succeeds without me starting it.
- [ ] Part 3: alert when `local` is nearly full, and when backups stop succeeding.
- [x] Copy data off-site, since `local` is on the same NVMe as the VMs. Done 26 Dec for the app data, not whole VMs: see [app-backups.md](../runbooks/app-backups.md).

The new space calculation is in the [backups runbook](../runbooks/backups.md#disk-space).
