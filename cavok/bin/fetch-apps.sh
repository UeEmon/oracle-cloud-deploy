#!/bin/sh
# Clone or fast-forward OpenWeather under apps/, then make sure the secrets files exist.
set -eu
cd "$(dirname "$0")/.."
mkdir -p apps
value() { sed -n "s/^$1=//p" .env 2>/dev/null | tail -1 | sed "s/^['\"]//;s/['\"]\$//"; }
ref=${OPENWEATHER_REF:-$(value OPENWEATHER_REF)}
ref=${ref:-main}
dir=apps/OpenWeather
export GIT_TERMINAL_PROMPT=0
if [ -d "$dir/.git" ]; then
	git -C "$dir" fetch --quiet origin "$ref" && git -C "$dir" checkout --quiet -B "$ref" FETCH_HEAD
else
	git clone --quiet --branch "$ref" https://github.com/UeEmon/OpenWeather.git "$dir"
fi
bin/init-secrets.sh
