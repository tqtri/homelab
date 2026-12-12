# Runbook: Intel iGPU passthrough to the Docker VM

How the Intel UHD 630 was handed to VM 110 on 12 Dec 2026, so Jellyfin can use Quick Sync for hardware transcoding.

## Why

Jellyfin converts video live (transcoding) when a device can't play a file's format. The iGPU's Quick Sync does this almost for free; the CPU alone struggles. PCI passthrough gives the whole GPU to one VM, where it looks like real hardware.

Trade-offs:
- The Proxmox host loses the GPU (the HDMI port stops showing a console partway through boot). Fine for a headless server.
- Only one VM can have it at a time.
- That VM can't take snapshots that include RAM or live-migrate. Nightly backups still work.

The **IOMMU** (Intel VT-d) makes this safe: it limits the device to the memory of the VM it was given to.

## 1. Check the IOMMU (Proxmox host)

```bash
dmesg | grep -i -e DMAR -e IOMMU | head -5
lspci -nn | grep -i vga                       # GPU at 00:02.0, ID 8086:9bc8
find /sys/kernel/iommu_groups/ -type l | grep 00:02
ls /sys/kernel/iommu_groups/0/devices/        # GPU should be alone in its group
```

`/sys/kernel/iommu_groups` only has entries when the IOMMU is on. If it is empty, enable VT-d in the BIOS.

## 2. Hand the GPU to VFIO (Proxmox host)

```bash
cat >> /etc/modules <<'EOT'
vfio
vfio_iommu_type1
vfio_pci
EOT
echo "options vfio-pci ids=8086:9bc8" > /etc/modprobe.d/vfio.conf
echo "blacklist i915" > /etc/modprobe.d/blacklist-i915.conf
update-initramfs -u -k all
reboot
```

| Line | What it does |
| --- | --- |
| `/etc/modules` | Loads VFIO, the driver that holds a device on behalf of a VM. |
| `vfio.conf` | VFIO claims the GPU (vendor 8086 Intel, device 9bc8 UHD 630) at boot. |
| `blacklist-i915` | The host's Intel graphics driver never grabs the GPU first. |
| `update-initramfs` | Rebuilds the early boot image so the rules apply from the start of boot. |

Check after reboot: `lspci -nnk -s 00:02.0` shows `Kernel driver in use: vfio-pci`.

## 3. Attach it to VM 110 (Proxmox host)

```bash
qm shutdown 110
qm set 110 --hostpci0 0000:00:02.0
qm start 110
```

## 4. Check inside the VM

```bash
lspci | grep -i vga      # UHD 630 shows up (at a new address, e.g. 00:10.0)
ls -l /dev/dri           # card0 and renderD128
```

`renderD128` is the render node: the file apps use to send work to the GPU. It belongs to the `render` group.

## Undo

On the host: `qm set 110 --delete hostpci0`, remove the two files in `/etc/modprobe.d/` and the three lines in `/etc/modules`, run `update-initramfs -u -k all` and reboot.
