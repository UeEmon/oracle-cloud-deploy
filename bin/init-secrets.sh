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
if [ ! -f env/enmea.env ]; then
	# eNMEA2000: APP_TOKEN signs in as administrator on its login screen; the database password stays inside the VM.
	printf 'APP_TOKEN=%s\nPOSTGRES_PASSWORD=%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 24)" > env/enmea.env
	echo "created env/enmea.env"
fi
if [ ! -f env/cavok.env ]; then
	# CAVOK's AI. Everybody sets their own keys on its settings screen; these are only for the first administrator. Without a key the documents
	# hold the charts, reports, rules and reference passages only, and the videos have subtitles only.
	printf "ANTHROPIC_API_KEY=\nOPENAI_API_KEY=\nGEMINI_API_KEY=\n# Defaults per step; empty lets the app choose from the keys above.\nCAVOK_WRITER=\nCAVOK_CHECKER=\nCAVOK_VOICE=\n# Sign-up and password reset mail (docs/CAVOK.md). Empty means both are closed.\nCAVOK_SMTP_URL=\nCAVOK_MAIL_FROM=\n# Share of donations for donors (docs/CAVOK.md). Empty means off.\nCAVOK_SPONSORS_WEBHOOK_SECRET=\nCAVOK_SENROLAB_SECRET=\n" > env/cavok.env
	echo "created env/cavok.env"
fi
