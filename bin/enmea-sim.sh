#!/bin/sh
# eNMEA2000's simulated AIS and ADS-B paths on this VM (overrides/enmea-ais.yaml, enmea-adsb.yaml) (owner, 2027-01-02).
# Simulated data is normally off, and off means stopped: the transmit emulators stream I/Q and the receivers
# demodulate it all the time, sending or not (about 0.4 CPU), so the containers only run while sending.
#   sh bin/enmea-sim.sh setup            build, register the receivers, create the containers stopped (up.sh)
#   sh bin/enmea-sim.sh on  [ais|adsb]   start a path (both if omitted), connect it to the app and send
#   sh bin/enmea-sim.sh off [ais|adsb]   stop it
#   sh bin/enmea-sim.sh status
# Receivers ais-cloud and adsb-cloud are registered in the app as simulated, with the tokens in
# env/enmea-sim.env (created here once).
set -u
cd "$(dirname "$0")/.."
action="${1:-status}"
chains="${2:-ais adsb}"
case "$chains" in ais|adsb|"ais adsb") ;; *) echo "usage: enmea-sim.sh setup|on|off|status [ais|adsb]" >&2; exit 2 ;; esac
if [ ! -f env/enmea-sim.env ]; then
	(umask 077
	{
		for v in AIS_TX_TOKEN AIS_RECEIVER_TOKEN AIS_RECEIVER_ENMEA_TOKEN ADSB_TX_TOKEN ADSB_RECEIVER_TOKEN ADSB_RECEIVER_ENMEA_TOKEN; do
			printf '%s=%s\n' "$v" "$(openssl rand -hex 24)"
		done
		printf 'AIS_RECEIVER_ID=ais-cloud\nADSB_RECEIVER_ID=adsb-cloud\n'
	} > env/enmea-sim.env)
	echo "created env/enmea-sim.env"
fi
val() { sed -n "s/^$1=//p" env/enmea-sim.env | tail -n 1; }
dc() { c=$1; shift; docker compose -p "enmea-$c" --env-file env/enmea-sim.env -f "apps/eNMEA2000/$c/compose.yaml" -f "overrides/enmea-$c.yaml" "$@"; }
step() { chain=$1; svc=$2; shift 2; dc "$chain" exec -T "$svc" python - "$@" < bin/enmea-sim-chain.py || { echo "WARN: $*" >&2; return 1; }; }
register() {  # id, name, token variable
	printf '%s' "$(val "$3")" | docker exec -i enmea-app-1 python -m app.receivers set "$1" --name "$2" --simulated --token-stdin \
		>/dev/null || echo "WARN: $1 not registered" >&2
}

case "$action" in
	setup)
		register ais-cloud 'NMEA受信部（クラウド模擬）' AIS_RECEIVER_ENMEA_TOKEN
		register adsb-cloud 'ADS-B受信部（クラウド模擬）' ADSB_RECEIVER_ENMEA_TOKEN
		for ch in $chains; do
			dc "$ch" build -q && dc "$ch" up --no-start || echo "WARN: the simulated $ch path was not set up" >&2
		done ;;
	on)
		for ch in $chains; do
			dc "$ch" up -d --wait || { echo "WARN: the simulated $ch path did not start" >&2; continue; }
			if [ "$ch" = ais ]; then
				step ais tx ais-tx && step ais receiver-router ais-receiver && step ais tx ais-tx-start \
					&& step ais simulator ais-simulator
			else
				step adsb receiver-router adsb-receiver && step adsb tx adsb-tx-start
			fi
		done ;;
	off)
		for ch in $chains; do dc "$ch" stop; done ;;
	status)
		for ch in $chains; do
			n=$(dc "$ch" ps --status running -q | wc -l)
			[ "$n" -gt 0 ] && echo "$ch: on ($n containers)" || echo "$ch: off"
		done ;;
	*) echo "usage: enmea-sim.sh setup|on|off|status [ais|adsb]" >&2; exit 2 ;;
esac
