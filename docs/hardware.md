# Hardware

The lab runs on one used business mini PC, bought in December 2026 and validated before the seller's trial period ended.

## Specs

| Part | Detail |
| --- | --- |
| Model | Lenovo ThinkCentre M80q Gen 1 (machine type 11DQ) |
| CPU | Intel Core i5-10500T, 6C/12T, 2.3 to 3.8 GHz, 35 W TDP |
| RAM | 2 x 16 GB SK Hynix DDR4 SO-DIMM (3200 rated, runs at 2666, the CPU's max), dual channel |
| Storage | Samsung PM991a 512 GB NVMe (OEM, DRAM-less) |
| Spare bay | One 2.5" SATA bay (caddy and cable not yet confirmed) |
| GPU | Intel UHD 630 (Comet Lake GT2), Quick Sync |
| Network | Intel I219-LM 1 GbE, Intel CNVi Wi-Fi (unused) |
| Power | 65 W Lenovo adapter (20 V, 3.25 A) |
| Max RAM | 64 GB (2 x 32 GB) per Lenovo PSREF |

## Validation (12 Dec 2026)

| Test | Tool | Result | Verdict |
| --- | --- | --- | --- |
| Memory | Memtest86+ 9.10 | 4 passes, 0 errors | Pass |
| SSD health | `smartctl` | PASSED, 1% used, 100% spare, 0 media errors, ~3,200 power-on hours, 3.65 TB written | Pass |
| SSD self-test | `smartctl -t short` | Completed without error | Pass |
| CPU under load | `stress-ng`, all cores, 30 min | Max package 74°C, held 3.4 to 3.5 GHz, no throttling | Pass |
| Virtualization | `/proc/cpuinfo`, ACPI DMAR | VT-x and VT-d enabled | Pass |
| iGPU | `lspci`, `/dev/dri` | UHD 630 on `i915`, `renderD128` present | Pass |

All checks ran from an Ubuntu 26.04 live USB with [`scripts/hwcheck.sh`](../scripts/hwcheck.sh).

Notes:
- The NVMe error log shows about 1,150 entries, all "Invalid Field in Command". These come from tools querying features the drive does not support and are harmless.
- 49 unsafe shutdowns on the SSD are normal for an ex-office machine.

## Firmware

| Component | Before | After | How |
| --- | --- | --- | --- |
| BIOS | M2WKT5AA (1.90, Jun 2023) | M2WKT65A (1.101, May 2026) | `fwupdmgr update` from the live USB (Lenovo publishes this model on LVFS) |
| Embedded controller | 256.17 | M2WCT18A (256.24) | Same |

## BIOS settings

| Setting | Value | Why |
| --- | --- | --- |
| Intel Virtualization Technology | Enabled | Needed for VMs |
| VT-d | Enabled | Needed for PCI/iGPU passthrough |
| After Power Loss | Power On | The lab comes back by itself after a power cut |
| Secure Boot | Disabled | Needed to boot Memtest86+; revisit after Proxmox install |

## Network

The home connection is behind ISP carrier-grade NAT (CGNAT): there is no public IPv4 and no port forwarding. Remote access therefore goes through Tailscale, and anything public needs a tunnel. See the remote-access decision record (Part 1).
