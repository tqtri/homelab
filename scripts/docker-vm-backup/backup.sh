#!/usr/bin/env bash
# Backs up the app data on the docker VM (110) to S3 with restic.
# Stops the apps that keep a database, copies, then starts them again.
# Runs as root from docker-vm-backup.timer. By hand: sudo bash backup.sh
# Needs /etc/restic/env (S3 keys, repository, password file, KUMA_PUSH_URL).
set -euo pipefail

set -a                     # pass everything in the env file on to restic
. /etc/restic/env
set +a
export RESTIC_CACHE_DIR=/var/cache/restic

# Uptime Kuma stops first and starts last, so it doesn't report the others as down.
stop_order=(uptime-kuma jellyfin lived-in)
start_order=(jellyfin lived-in uptime-kuma)

paths=(
  /srv/jellyfin/config
  /srv/uptime-kuma
  /srv/caddy
  /srv/lived-in
  /home/tri/homelab/compose/caddy/.env
  /home/tri/homelab/compose/lived-in/.env
)

# Remember what was running, so an app I stopped on purpose stays stopped.
running=" $(docker ps --format '{{.Names}}' | tr '\n' ' ') "
was_running() { [[ "$running" == *" $1 "* ]]; }

start_apps() {
  local app failed=0
  for app in "${start_order[@]}"; do
    if was_running "$app"; then docker start "$app" >/dev/null || failed=1; fi
  done
  return "$failed"
}

# Runs however the script ends: start the apps, then tell Uptime Kuma how it went.
# If this never runs, Kuma alerts because the daily message is missing.
finish() {
  local status=$? result="status=up&msg=OK"
  trap - EXIT
  start_apps || status=1
  if [ "$status" -ne 0 ]; then result="status=down&msg=backup-failed"; fi
  # Kuma needs a moment to start, so keep trying for about 2 minutes.
  curl -fsS -m 10 --retry 24 --retry-delay 5 --retry-all-errors -o /dev/null \
    "$KUMA_PUSH_URL?$result" || echo "Could not reach Uptime Kuma" >&2
  echo "Finished with status $status"
  exit "$status"
}
trap finish EXIT
trap 'exit 130' INT TERM

restic unlock              # removes only stale locks, left by a run that was cut off

for app in "${stop_order[@]}"; do
  if was_running "$app"; then docker stop "$app" >/dev/null; fi
done
restic backup --host docker "${paths[@]}"
start_apps                 # the copy is done: the rest doesn't need the apps stopped

restic forget --group-by host --keep-daily 7 --keep-weekly 4 --prune
restic check
