#!/bin/sh
# Create the settings of the apps that need nothing from the owner, with fresh random secrets.
# Existing values are never changed. Read a token on the VM, e.g. grep BACCHUS_USERS env/bacchus.env
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir -p env
if [ ! -f env/bacchus.env ]; then
	# BACCHUS_USERS: a system administrator token (creates tenants and the first password users on screen)
	# and the owner's token for the default tenant. BACCHUS_SECRET_KEY encrypts AI keys and MFA secrets in
	# the database; it lives here, not in the bacchus-data volume, so a volume backup alone can't decrypt them.
	# Add GEMINI_API_KEY and GEMINI_MODEL here to read labels with AI in the default tenant.
	printf "BACCHUS_USERS='{\"%s\": {\"name\": \"運営\", \"role\": \"system_admin\"}, \"%s\": \"owner\"}'\nBACCHUS_SECRET_KEY=%s\nBACCHUS_TRUST_PROXY=1\nGEMINI_API_KEY=\nGEMINI_MODEL=\n" \
		"$(openssl rand -hex 24)" "$(openssl rand -hex 24)" "$(openssl rand -base64 32 | tr '+/' '-_' | tr -d '=\n')" > env/bacchus.env
	echo "created env/bacchus.env"
fi
if [ ! -f env/cavok.env ]; then
	# CAVOK's AI briefing videos (OpenWeather briefing/). An AI without a key is not offered; with no key at all the
	# script is the fixed template and the video has subtitles only. Gemini can also be a key of a project without billing.
	printf "ANTHROPIC_API_KEY=\nOPENAI_API_KEY=\nGEMINI_API_KEY=\n# Defaults per step; empty lets the app choose from the keys above.\nBRIEFING_WRITER=\nBRIEFING_CHECKER=\nBRIEFING_TTS=\n" > env/cavok.env
	echo "created env/cavok.env"
fi
