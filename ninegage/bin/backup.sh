#!/bin/sh
# Back up production's data, the terminal's posts and the train depot's list, all encrypted with NINEGAGE_BACKUP_KEY,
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
plain=$(mktemp -d)
trap 'rm -rf "$out" "$plain"' EXIT
docker compose exec -T nine-gage node --disable-warning=ExperimentalWarning scripts/backup.mjs > "$out/ninegage.ngbak"
chmod 644 "$out/ninegage.ngbak"
[ -s "$out/ninegage.ngbak" ] || { echo "empty backup" >&2; exit 1; }
# The terminal and the train depot are encrypted too, in the same format and with the same key as scripts/backup.mjs. They hold
# more than public posts: videos waiting for review, whether a sender is under 18, and report texts.
# The key stays inside the nine-gage container; the plain copy stays in a folder only this user can read.
encrypt='const c=require("node:crypto"),k=(process.env.NINEGAGE_BACKUP_KEY||"").trim();if(k.length<32)process.exit(2);const iv=c.randomBytes(12),e=c.createCipheriv("aes-256-gcm",c.createHash("sha256").update(k).digest(),iv),o=process.stdout;o.write(Buffer.concat([Buffer.from("NGBAK1\n"),iv]));e.on("end",()=>o.write(e.getAuthTag()));e.pipe(o,{end:false});process.stdin.pipe(e)'
# save <service> <database>: a consistent copy by VACUUM INTO, then encrypted as <service>.ngbak.
save() {
	docker compose exec -T "$1" node --disable-warning=ExperimentalWarning -e "const fs=require('node:fs');fs.rmSync('/data/backup.sqlite',{force:true});new (require('node:sqlite').DatabaseSync)('/data/$2').exec(\"VACUUM INTO '/data/backup.sqlite'\")"
	docker compose exec -T "$1" cat /data/backup.sqlite > "$plain/$1.sqlite"
	docker compose exec -T "$1" rm -f /data/backup.sqlite
	[ -s "$plain/$1.sqlite" ] || { echo "empty $1 backup" >&2; exit 1; }
	docker compose exec -T nine-gage node -e "$encrypt" < "$plain/$1.sqlite" > "$out/$1.ngbak"
	rm -f "$plain/$1.sqlite"
	chmod 644 "$out/$1.ngbak"
	[ -s "$out/$1.ngbak" ] || { echo "empty encrypted $1 backup" >&2; exit 1; }
}
save terminal terminal.sqlite
# The vehicle packs themselves are not copied: they are the posters' own files, and they can post them again.
save depot depot.sqlite
docker build --quiet --tag chuck-backup ../backup >/dev/null
docker run --rm --network host -e BACKUP_BUCKET -e BACKUP_KEEP_DAYS -v "$out:/backup:ro" chuck-backup /backup "${prefix:-ninegage}/$(date -u +%Y-%m-%dT%H%M%SZ)"
