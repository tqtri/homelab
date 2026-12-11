#!/usr/bin/env bash
# Homelab Part 0: hardware check for the ThinkCentre M80q.
# Run from an Ubuntu live USB ("Try Ubuntu"), with the box on Ethernet:
#   sudo bash hwcheck.sh            # full run, includes 30-min stress test
#   sudo bash hwcheck.sh --quick    # skip the stress test (about 2 minutes)
# Writes everything to hwcheck-<date>.txt next to where you run it.
# It only reads hardware info and loads the CPU. It does not write to any disk.

set -u
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
QUICK=0; [ "${1:-}" = "--quick" ] && QUICK=1
OUT="hwcheck-$(date +%Y%m%d-%H%M).txt"
exec > >(tee "$OUT") 2>&1
sec() { printf '\n===== %s =====\n' "$1"; }

sec "Installing tools"
add-apt-repository -y universe >/dev/null 2>&1
apt-get update -qq && apt-get install -y -qq smartmontools nvme-cli stress-ng lm-sensors dmidecode pciutils >/dev/null
sensors-detect --auto >/dev/null 2>&1

sec "System (model, machine type, serial)"
dmidecode -t system | grep -E 'Manufacturer|Product Name|Version|Serial Number'
sec "BIOS"
dmidecode -t bios | grep -E 'Vendor|Version|Release Date'

sec "CPU"
lscpu | grep -E 'Model name|^CPU\(s\)|Thread|Core|MHz'
echo -n "VT-x (vmx flag present): "; grep -q -w vmx /proc/cpuinfo && echo YES || echo "NO -> enable Intel Virtualization Technology in BIOS"
echo -n "VT-d (DMAR table present): "; [ -e /sys/firmware/acpi/tables/DMAR ] && echo YES || echo "NO -> enable VT-d in BIOS"

sec "Memory"
free -h | head -2
dmidecode -t memory | grep -E '^\s+(Size|Locator|Speed|Configured Memory Speed|Manufacturer|Part Number):' | grep -v 'Bank Locator'

sec "GPU (Quick Sync needs the Intel iGPU + /dev/dri)"
lspci -k | grep -A3 -E 'VGA|Display'
ls -l /dev/dri 2>/dev/null || echo "/dev/dri missing"

sec "Network"
lspci | grep -i -E 'ethernet|network'
ip -br link

sec "Disks"
lsblk -d -o NAME,MODEL,SIZE,TYPE,TRAN,ROTA
for d in /dev/nvme?n1; do
  [ -e "$d" ] || continue
  sec "SMART $d"
  smartctl -a "$d"
  sec "NVMe self-test $d (short, ~2 min)"
  smartctl -t short "$d" >/dev/null 2>&1 && sleep 130 && smartctl -l selftest "$d"
done
for d in /dev/sd?; do
  [ -e "$d" ] || continue
  # skip the USB stick we booted from
  [ "$(lsblk -dno TRAN "$d")" = "usb" ] && continue
  sec "SMART $d"; smartctl -a "$d"
done

sec "Temperatures at idle"
sensors

if [ "$QUICK" -eq 0 ]; then
  sec "Stress test: all cores, 30 minutes (temps logged every 30 s)"
  stress-ng --cpu 0 --timeout 30m >/dev/null 2>&1 &
  SP=$!
  MAX=0
  while kill -0 "$SP" 2>/dev/null; do
    T=$(sensors | awk '/Package id 0/ {gsub(/[+°C]/,"",$4); print int($4)}')
    F=$(awk '/MHz/ {s+=$4; n++} END {if (n) printf "%d", s/n}' /proc/cpuinfo)
    echo "$(date +%T)  package ${T:-?}C  avg ${F:-?} MHz"
    [ -n "$T" ] && [ "$T" -gt "$MAX" ] && MAX=$T
    sleep 30
  done
  echo "MAX PACKAGE TEMP: ${MAX}C  (pass if under ~90C)"
  dmesg | grep -i -E 'throttl|thermal' | tail -5
fi

sec "Done"
echo "Saved to $OUT. Copy it off the USB stick and send it to the thread."
