#!/bin/sh
# Clone or fast-forward each app under apps/. Pass a ref to pin CHUCK, e.g. a branch or tag.
set -eu
cd "$(dirname "$0")/.."
mkdir -p apps
fetch() {
	dir=apps/$1 url=$2 ref=$3
	if [ -d "$dir/.git" ]; then
		git -C "$dir" fetch --quiet origin "$ref" && git -C "$dir" checkout --quiet -B "$ref" FETCH_HEAD
	else
		git clone --quiet --branch "$ref" "$url" "$dir"
	fi
}
# Keep the copy already on the VM when a fetch fails (e.g. a private repo and no credentials here).
keep() {
	[ -d "apps/$1/.git" ] || return 1
	echo "warning: could not fetch $1; keeping $(git -C "apps/$1" rev-parse --short HEAD)" >&2
}
export GIT_TERMINAL_PROMPT=0
# CHUCK is the public edition; the main line stays private.
fetch CHUCK https://github.com/${CHUCK_REPO:-UeEmon/CHUCK-public-}.git "${CHUCK_REF:-main}"
# 要件ナビ is private and runs from its published image: only its deploy/docker/compose.yml is read here,
# so the copy already on the VM is enough when the fetch fails.
fetch ai-requirements-navigator https://github.com/UeEmon/ai-requirements-navigator.git "${ARN_REF:-main}" || keep ai-requirements-navigator
fetch BACCHUS-SYSTEM https://github.com/UeEmon/BACCHUS-SYSTEM.git "${BACCHUS_REF:-main}"
# CAVOK is built here from its source.
fetch OpenWeather https://github.com/UeEmon/OpenWeather.git "${OPENWEATHER_REF:-main}"
# eNMEA2000 (NMEA Observatory), built here from its source.
fetch eNMEA2000 https://github.com/UeEmon/eNMEA2000.git "${ENMEA_REF:-main}"
# 要件ナビ's compose reads env_file .env in its own folder.
ln -sf ../../../../env/arn.env apps/ai-requirements-navigator/deploy/docker/.env
bin/init-secrets.sh
