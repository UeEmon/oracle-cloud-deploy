#!/bin/sh
# Start or rebuild every system, and remove containers of systems taken out of compose.yaml.
set -eu
cd "$(dirname "$0")/.."
# The network Caddy shares with the eNMEA2000 project.
docker network inspect edge >/dev/null 2>&1 || docker network create edge >/dev/null
docker compose up -d --build --remove-orphans
# eNMEA2000 is its own project (its services are also called app and db): the web app and its database only.
# A failed build is reported, but the other systems stay updated.
docker compose -p enmea --env-file env/enmea.env -f apps/eNMEA2000/compose.yaml -f overrides/enmea.yaml up -d --build app db \
	|| echo "WARN: eNMEA2000 did not start; the other systems are up" >&2
# The caddy directory is a bind mount, so a new site is not picked up unless Caddy reloads.
# reload checks the new file first and keeps the running config when it is invalid.
docker compose exec -T https-proxy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile \
	|| echo "WARN: Caddy kept its previous config" >&2
