#!/bin/sh
# Refuse to start if a public app would come up with development settings.
set -eu
cd "$(dirname "$0")/.."
# Refuse an empty or old OpenWeather checkout. Without cavok/users.py it has no login, and Caddy would open it to everybody.
for asset in Dockerfile requirements.txt cavok/server.py cavok/library.json web/index.html web/document.js cavok/users.py web/login.js; do
	[ -s "apps/OpenWeather/$asset" ] || { echo "Missing apps/OpenWeather/$asset; merge the CAVOK with logins in OpenWeather and run bin/fetch-apps.sh" >&2; exit 1; }
done
config=$(docker compose config --format json)
check() {
	actual=$(printf '%s' "$config" | python3 -c "import json,sys;print(json.load(sys.stdin)['services']['$1']['environment'].get('$2',''))")
	[ "$actual" = "$3" ] || { echo "$1 $2 is '$actual', expected '$3'" >&2; exit 1; }
}
check app AUTH_MODE local
check app NODE_ENV production
# CHUCK must run the public edition, with an admin secret only the proxy knows.
command=$(printf '%s' "$config" | python3 -c "import json,sys;print(' '.join(json.load(sys.stdin)['services']['hf-propagation'].get('command') or []))")
[ "$command" = "python public_server.py" ] || { echo "hf-propagation command is '$command', expected 'python public_server.py'" >&2; exit 1; }
secret=$(printf '%s' "$config" | python3 -c "import json,sys;print(json.load(sys.stdin)['services']['hf-propagation']['environment'].get('CHUCK_ADMIN_SECRET',''))")
[ "${#secret}" -ge 32 ] || { echo "CHUCK_ADMIN_SECRET must be 32 or more characters" >&2; exit 1; }
# The position gateway's TCP/UDP input faces the internet: only senders with a stream key.
stream=$(printf '%s' "$config" | python3 -c "import json,sys;e=json.load(sys.stdin)['services']['position-gateway']['environment'];print(e.get('HF_GATEWAY_NMEA_STREAM',''),e.get('HF_GATEWAY_NMEA_REQUIRE_KEY',''))")
[ "${stream% *}" != 1 ] || [ "${stream#* }" = 1 ] || { echo "position-gateway HF_GATEWAY_NMEA_REQUIRE_KEY must be 1 when the TCP/UDP input is on" >&2; exit 1; }
# Its web screen and HTTP APIs stay on the VM; only the NMEA port is public.
web=$(printf '%s' "$config" | python3 -c "import json,sys;print(' '.join(str(p.get('host_ip')) for p in json.load(sys.stdin)['services']['position-gateway'].get('ports',[]) if str(p.get('target'))=='8001'))")
[ "$web" = "127.0.0.1" ] || { echo "position-gateway web port binds to '$web', expected '127.0.0.1'" >&2; exit 1; }
# The gateway simulator has no login: only Caddy (with the admin password) may reach it.
simports=$(printf '%s' "$config" | python3 -c "import json,sys;print(len(json.load(sys.stdin)['services'].get('gateway-simulator',{}).get('ports') or []))")
[ "$simports" = 0 ] || { echo "gateway-simulator must not publish ports; it is reached only through Caddy" >&2; exit 1; }
# CAVOK trusts the proxy's headers and leaves /setup to Caddy's password: only Caddy may reach it.
n=$(printf '%s' "$config" | python3 -c "import json,sys;print(len(json.load(sys.stdin)['services']['cavok'].get('ports') or []))")
[ "$n" = 0 ] || { echo "cavok must not publish ports; it is reached only through Caddy" >&2; exit 1; }
# No headless browser and no local speech engine on this 1 OCPU / 6GB VM.
[ "$(printf '%s' "$config" | python3 -c "import json,sys;print(1 if 'voicevox' in json.load(sys.stdin)['services'] else 0)")" = 0 ] \
	|| { echo "voicevox does not run on this VM: CAVOK speaks through the Gemini / OpenAI APIs" >&2; exit 1; }
if grep -qiE '^FROM .*playwright' apps/OpenWeather/Dockerfile; then
	echo "apps/OpenWeather renders with a headless browser; this VM runs only the SVG + ffmpeg version" >&2; exit 1
fi
# Nine-Gage runs on its own VM (ninegage/), not on this VM.
for svc in nine-gage nine-gage-staging; do
	gone=$(printf '%s' "$config" | python3 -c "import json,sys;print(1 if '$svc' in json.load(sys.stdin)['services'] else 0)")
	[ "$gone" = 0 ] || { echo "$svc does not run on this VM (removed 2026-11-16)" >&2; exit 1; }
done
# eNMEA2000 (its own project): only Caddy reaches the screen, the receivers come in and the raw output goes out
# on the VM's loopback only (SSH tunnels from home), receivers must be registered, and its login cookie must be HTTPS-only.
if [ -f apps/eNMEA2000/compose.yaml ]; then
	enmea=$(docker compose -p enmea --env-file env/enmea.env -f apps/eNMEA2000/compose.yaml -f overrides/enmea.yaml config --format json)
	printf '%s' "$enmea" | python3 -c "
import json,sys
s=json.load(sys.stdin)['services']
assert not s['db'].get('ports'), 'eNMEA2000 db must not publish ports'
ports=sorted((p.get('host_ip'), str(p.get('published')), p.get('protocol','tcp')) for p in s['app'].get('ports') or [])
assert ports==[('127.0.0.1','10111','tcp'),('127.0.0.1','10115','tcp'),('127.0.0.1','10130','tcp')], 'eNMEA2000 may publish only 127.0.0.1:10111, :10115 (receivers) and :10130 (raw output), all reached by SSH tunnel: %s' % ports
assert s['app']['environment'].get('RECEIVER_AUTH')=='required', 'eNMEA2000 needs RECEIVER_AUTH=required'
assert str(s['app']['environment'].get('COOKIE_SECURE')).lower()=='true', 'eNMEA2000 needs COOKIE_SECURE=true'
assert int(s['app']['environment'].get('MAX_EVENTS') or 0)>0, 'eNMEA2000 needs MAX_EVENTS (a cap on stored history; the VM disk is shared)'
" || exit 1
	# Its simulated paths: settings pages on loopback only, nothing else published, and capped CPU.
	[ -f env/enmea-sim.env ] || printf 'AIS_TX_TOKEN=x\nAIS_RECEIVER_TOKEN=x\nADSB_TX_TOKEN=x\nADSB_RECEIVER_TOKEN=x\n' > /tmp/enmea-sim-check.env
	simenv=env/enmea-sim.env; [ -f "$simenv" ] || simenv=/tmp/enmea-sim-check.env
	for chain in ais adsb; do
		docker compose -p enmea-$chain --env-file "$simenv" -f apps/eNMEA2000/$chain/compose.yaml -f overrides/enmea-$chain.yaml config --format json | python3 -c "
import json,sys
s=json.load(sys.stdin)['services']
for name,v in s.items():
    for p in v.get('ports') or []:
        assert p.get('host_ip')=='127.0.0.1' and p.get('protocol','tcp')=='tcp', '$chain %s may publish on 127.0.0.1 only: %s' % (name,p)
    assert float(v.get('cpus') or 0)>0, '$chain %s needs a CPU cap' % name
" || exit 1
	done
fi
echo "config OK"
