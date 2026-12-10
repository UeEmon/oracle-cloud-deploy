#!/bin/sh
# Back up the collector's data to Object Storage under <BACKUP_PREFIX>/<time>/. Run daily by systemd/cavok-backup.timer.
# The briefing videos are not backed up: they are made again from the data, and only the newest 30 are kept anyway.
# Secrets (.env, env/*.env) are not included. Uses ../backup (the VM's instance principal).
set -eu
cd "$(dirname "$0")/.."
value() { sed -n "s/^$1=//p" .env | tail -1 | sed "s/^['\"]//;s/['\"]\$//"; }
BACKUP_BUCKET=$(value BACKUP_BUCKET)
BACKUP_KEEP_DAYS=$(value BACKUP_KEEP_DAYS)
prefix=$(value BACKUP_PREFIX)
export BACKUP_BUCKET BACKUP_KEEP_DAYS
out=$(mktemp -d)
# The upload container runs as nobody and must read this folder.
chmod 755 "$out"
trap 'rm -rf "$out"' EXIT
# SQLite is copied with its backup API, and the public query points (a short-lived cache) are left out (../backup/snapshot.py).
docker run --rm -v cavok_ocean-data:/src:ro -v "$PWD/../backup/snapshot.py:/snapshot.py:ro" python:3.12-slim python -I /snapshot.py /src > "$out/ocean-data.tar.gz"
chmod 644 "$out/ocean-data.tar.gz"
[ -s "$out/ocean-data.tar.gz" ] || { echo "empty backup" >&2; exit 1; }
docker build --quiet --tag chuck-backup ../backup >/dev/null
docker run --rm --network host -e BACKUP_BUCKET -e BACKUP_KEEP_DAYS -v "$out:/backup:ro" chuck-backup /backup "${prefix:-cavok}/$(date -u +%Y-%m-%dT%H%M%SZ)"
