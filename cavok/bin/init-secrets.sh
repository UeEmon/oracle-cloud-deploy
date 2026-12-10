#!/bin/sh
# Create the settings files that hold secrets, if missing. Existing files are never changed.
# The AI keys stay empty: the owner adds them on the VM (README). Keep a copy on the owner's Mac (~/.chuck-deploy/cavok/).
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir -p env
rand() { openssl rand -base64 18 | tr -d '/+='; }
# The admin password for /collector/ and /briefing/ (AI calls cost money). Read it with: grep password env/admin-auth.env
if [ ! -f env/admin-auth.env ]; then
	password=$(rand)
	hash=$(docker run --rm caddy:2.8.4 caddy hash-password --plaintext "$password")
	# Single quotes: Compose would otherwise read the $ in the hash as variables.
	printf "# password: %s\nCAVOK_ADMIN_USER=admin\nCAVOK_ADMIN_HASH='%s'\n" "$password" "$hash" > env/admin-auth.env
	echo "created env/admin-auth.env"
fi
# The briefing service. An AI without a key is not offered; with no key at all it uses the fixed template and VOICEVOX.
if [ ! -f env/briefing.env ]; then
	cat > env/briefing.env <<EOT
ANTHROPIC_API_KEY=
OPENAI_API_KEY=
GEMINI_API_KEY=
# Defaults per step (empty: Claude writes if it has a key, another AI checks, VOICEVOX speaks).
BRIEFING_WRITER=
BRIEFING_CHECKER=
BRIEFING_TTS=voicevox
# Only when a provider renames or retires a model (briefing/README.md in OpenWeather).
# CLAUDE_MODEL=claude-opus-5-5
# OPENAI_MODEL=gpt-5.5
# GEMINI_MODEL=gemini-3.8-flash
# OPENAI_TTS_MODEL=gpt-4o-mini-tts
# GEMINI_TTS_MODEL=gemini-3.8-flash-tts
# VOICEVOX_SPEAKER=13
# BRIEFING_GSI_TILES=1
EOT
	echo "created env/briefing.env"
fi
