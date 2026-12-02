#!/bin/sh
# Back up production's data, encrypted by the app (NINEGAGE_BACKUP_KEY), the terminal's posts and the train depot's list
# to Object Storage under <BACKUP_PREFIX>/<time>/.
# Run daily by systemd/ninegage-backup.timer. Staging is not backed up. Uses ../backup (the VM's instance principal).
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
docker compose exec -T nine-gage node --disable-warning=ExperimentalWarning scripts/backup.mjs > "$out/ninegage.ngbak"
chmod 644 "$out/ninegage.ngbak"
[ -s "$out/ninegage.ngbak" ] || { echo "empty backup" >&2; exit 1; }
# The terminal's posts (public layouts and SenroLab user names, no secrets): a consistent copy by VACUUM INTO.
docker compose exec -T terminal node --disable-warning=ExperimentalWarning -e "const fs=require('node:fs');fs.rmSync('/data/backup.sqlite',{force:true});new (require('node:sqlite').DatabaseSync)('/data/terminal.sqlite').exec(\"VACUUM INTO '/data/backup.sqlite'\")"
docker compose exec -T terminal cat /data/backup.sqlite > "$out/terminal.sqlite"
docker compose exec -T terminal rm -f /data/backup.sqlite
chmod 644 "$out/terminal.sqlite"
[ -s "$out/terminal.sqlite" ] || { echo "empty terminal backup" >&2; exit 1; }
# The train depot's list and reports (vehicle names, SenroLab user names, report texts). The vehicle packs themselves are not
# copied: they are the posters' own files, and they can post them again.
docker compose exec -T depot node --disable-warning=ExperimentalWarning -e "const fs=require('node:fs');fs.rmSync('/data/backup.sqlite',{force:true});new (require('node:sqlite').DatabaseSync)('/data/depot.sqlite').exec(\"VACUUM INTO '/data/backup.sqlite'\")"
docker compose exec -T depot cat /data/backup.sqlite > "$out/depot.sqlite"
docker compose exec -T depot rm -f /data/backup.sqlite
chmod 644 "$out/depot.sqlite"
[ -s "$out/depot.sqlite" ] || { echo "empty depot backup" >&2; exit 1; }
docker build --quiet --tag chuck-backup ../backup >/dev/null
docker run --rm --network host -e BACKUP_BUCKET -e BACKUP_KEEP_DAYS -v "$out:/backup:ro" chuck-backup /backup "${prefix:-ninegage}/$(date -u +%Y-%m-%dT%H%M%SZ)"
