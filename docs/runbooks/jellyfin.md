# Runbook: Jellyfin with Quick Sync

Jellyfin runs on the docker VM (110) from [`compose/jellyfin/compose.yaml`](../../compose/jellyfin/compose.yaml). Set up and tested on 12 Dec 2026 with a small test library on the NVMe; there is no media drive yet. Needs the iGPU passed through first: [igpu-passthrough.md](igpu-passthrough.md).

## Deploy (on VM 110)

```bash
git clone https://github.com/tqtri/homelab.git ~/homelab     # once; afterwards: git pull
sudo mkdir -p /srv/jellyfin/config /srv/jellyfin/cache /srv/media/movies
sudo chown -R tri:tri /srv/jellyfin /srv/media
getent group render          # GID must match group_add in compose.yaml (990 on VM 110)
cd ~/homelab/compose/jellyfin && docker compose up -d
```

Web UI: `http://192.168.1.30:8096`. Library "Movies" points to `/media/movies` (the container's view of `/srv/media/movies`).

| Path on VM | In container | Notes |
| --- | --- | --- |
| `/srv/jellyfin/config` | `/config` | Settings, users, library database. **Back this up.** |
| `/srv/jellyfin/cache` | `/cache` | Thumbnails, transcode temp files. Safe to lose. |
| `/srv/media` | `/media` (read-only) | The videos. |

## Hardware transcoding settings

Dashboard > Playback > Transcoding:
- Hardware acceleration: Intel QuickSync (QSV), device `/dev/dri/renderD128`
- Hardware decoding: H264, HEVC, MPEG2, VC1, VP8, VP9, HEVC 10bit, VP9 10bit (not AV1: UHD 630 can't decode it)
- Intel Low-Power encoders: off (needs GuC/HuC firmware on this generation)

## Check that the GPU does the work

Play a video at a lower quality than the file (gear > Quality) to force a transcode, then on the VM:

```bash
LOG=$(ls -t /srv/jellyfin/config/log/FFmpeg.Transcode* | head -1)
grep -o -E "h264_qsv|hevc_qsv|-hwaccel [a-z]+|-init_hw_device [^ ]+" "$LOG" | sort -u
docker stats --no-stream jellyfin
```

Expected: `-hwaccel vaapi` (GPU decode), `h264_qsv` (GPU encode), low CPU. `libx264` instead means it fell back to the CPU: check the render GID.

`intel_gpu_top` does not work inside the VM ("Failed to detect engines"): the GPU's performance counters aren't exposed to a passed-through VM. Transcoding is unaffected.

## Update

```bash
# change the image tag in compose.yaml, commit and push from the PC, then on VM 110:
cd ~/homelab && git pull && cd compose/jellyfin && docker compose up -d
```

The container is replaced; everything in `/srv/jellyfin` stays.
