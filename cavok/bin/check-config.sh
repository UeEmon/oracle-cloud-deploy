#!/bin/sh
# Refuse to start CAVOK's VM with a broken OpenWeather checkout, missing secrets, extra ports or a shared network.
set -eu
cd "$(dirname "$0")/.."
fail() { echo "$*" >&2; exit 1; }
# An empty or old checkout would serve a broken site or fail to build the briefing service.
for asset in index.html app.js weather.mjs briefing.html briefing.js vendor/cesium/Cesium.js \
	collector/Dockerfile collector/server.py collector/aviation.py collector/sources.json \
	briefing/Dockerfile briefing/server.py briefing/render/index.html; do
	[ -s "apps/OpenWeather/$asset" ] || fail "Missing apps/OpenWeather/$asset; merge OpenWeather's aviation and briefing changes and run bin/fetch-apps.sh"
done
config=$(docker compose config --format json)
py() { printf '%s' "$config" | python3 -c "import json,sys;c=json.load(sys.stdin);s=c['services'];$1"; }
[ "$(py "print(' '.join(sorted(s)))")" = "briefing https-proxy ocean-data voicevox" ] || fail "only briefing, https-proxy, ocean-data and voicevox may run here"
# Only Caddy publishes ports; everything else stays on the Docker networks.
for svc in ocean-data briefing voicevox; do
	[ "$(py "print(len(s['$svc'].get('ports') or []))")" = 0 ] || fail "$svc must not publish host ports"
done
nets() { py "print(' '.join(sorted((s['$1'].get('networks') or {'default':None}).keys())))"; }
[ "$(nets ocean-data)" = edge ] || fail "ocean-data must be on edge only, got '$(nets ocean-data)'"
[ "$(nets briefing)" = "edge voice" ] || fail "briefing must be on edge and voice only, got '$(nets briefing)'"
[ "$(nets voicevox)" = voice ] || fail "voicevox must be on voice only, got '$(nets voicevox)'"
[ "$(nets https-proxy)" = edge ] || fail "Caddy must be on edge only, got '$(nets https-proxy)'"
[ "$(py "print(1 if c['networks']['voice'].get('internal') else 0)")" = 1 ] || fail "the voice network must be internal (VOICEVOX needs no internet)"
# The admin pages need a password (compose config writes each \$ of the hash as \$\$): they change the collector and spend money on AI calls.
[ "$(py "e=s['https-proxy']['environment'];print(1 if e.get('CAVOK_ADMIN_USER') and e.get('CAVOK_ADMIN_HASH','').replace('\$\$','\$').startswith('\$2') else 0)")" = 1 ] \
	|| fail "env/admin-auth.env needs CAVOK_ADMIN_USER and a bcrypt CAVOK_ADMIN_HASH (bin/init-secrets.sh)"
echo "config OK"
