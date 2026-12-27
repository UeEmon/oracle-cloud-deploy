#!/bin/sh
# Refuse to start Nine-Gage's VM with a local build, missing secrets, extra ports or a shared network.
set -eu
cd "$(dirname "$0")/.."
config=$(docker compose config --format json)
py() { printf '%s' "$config" | python3 -c "import json,sys;c=json.load(sys.stdin);s=c['services'];$1"; }
fail() { echo "$*" >&2; exit 1; }
[ "$(py "print(' '.join(sorted(s)))")" = "depot https-proxy nine-gage nine-gage-staging papercraft terminal" ] || fail "only depot, https-proxy, nine-gage, nine-gage-staging, papercraft and terminal may run here"
for svc in nine-gage nine-gage-staging; do
	case "$(py "print('' if 'build' in s['$svc'] else s['$svc'].get('image',''))")" in
		ghcr.io/ueemon/nine-gage-systems:?*) ;;
		*) fail "$svc must run ghcr.io/ueemon/nine-gage-systems:<tag> without build" ;;
	esac
	[ "$(py "print(len(s['$svc'].get('ports') or []))")" = 0 ] || fail "$svc must not publish host ports"
	[ "$(py "e=s['$svc']['environment'];print(e.get('NODE_ENV'),e.get('NINEGAGE_DATA_DIR'))")" = "production /data" ] || fail "$svc needs NODE_ENV=production and NINEGAGE_DATA_DIR=/data"
	[ "$(py "e=s['$svc']['environment'];print(1 if e.get('NINEGAGE_ADMIN_USER') and len(e.get('NINEGAGE_ADMIN_PASSWORD',''))>=10 and len(e.get('NINEGAGE_SECRET_KEY',''))>=32 else 0)")" = 1 ] \
		|| fail "$svc needs NINEGAGE_ADMIN_USER, a NINEGAGE_ADMIN_PASSWORD of 10+ and a NINEGAGE_SECRET_KEY of 32+ characters (bin/init-secrets.sh)"
done
[ "$(py "print(1 if len(s['nine-gage']['environment'].get('NINEGAGE_BACKUP_KEY',''))>=32 else 0)")" = 1 ] || fail "env/ninegage.env needs a NINEGAGE_BACKUP_KEY of 32+ characters (bin/init-secrets.sh)"
[ "$(py "e=s['nine-gage']['environment'];print(e.get('NINEGAGE_PUBLIC_URL',''),e.get('NINEGAGE_HOME_URL',''),e.get('NINEGAGE_COOKIE_DOMAIN',''))")" = \
	"https://platform.$(py "print(s['https-proxy']['environment']['NINEGAGE_DOMAIN'])") https://www.$(py "print(s['https-proxy']['environment']['NINEGAGE_DOMAIN'])") $(py "print(s['https-proxy']['environment']['NINEGAGE_DOMAIN'])")" ] \
	|| fail "nine-gage needs NINEGAGE_PUBLIC_URL=https://platform.<NINEGAGE_DOMAIN>, NINEGAGE_HOME_URL=https://www.<NINEGAGE_DOMAIN> and NINEGAGE_COOKIE_DOMAIN=<NINEGAGE_DOMAIN>"
[ "$(py "e=s['nine-gage-staging']['environment'];print(e.get('NINEGAGE_HOME_URL',''),e.get('NINEGAGE_COOKIE_DOMAIN',''))")" = " " ] || fail "staging must keep its own address and cookie (no NINEGAGE_HOME_URL or NINEGAGE_COOKIE_DOMAIN)"
# Each app on its own network, shared only with Caddy.
nets() { py "print(' '.join(sorted((s['$1'].get('networks') or {'default':None}).keys())))"; }
[ "$(nets nine-gage)" = "papercraft prod-edge" ] || fail "nine-gage must be on prod-edge and papercraft only, got '$(nets nine-gage)'"
[ "$(nets nine-gage-staging)" = staging-edge ] || fail "nine-gage-staging must be on staging-edge only, got '$(nets nine-gage-staging)'"
# The papercraft generator: CI image, no host port, reachable only from nine-gage, with a shared token.
case "$(py "print('' if 'build' in s['papercraft'] else s['papercraft'].get('image',''))")" in
	ghcr.io/ueemon/ai-paper-modelar:?*) ;;
	*) fail "papercraft must run ghcr.io/ueemon/ai-paper-modelar:<tag> without build" ;;
esac
[ "$(py "print(len(s['papercraft'].get('ports') or []))")" = 0 ] || fail "papercraft must not publish host ports"
[ "$(nets papercraft)" = "papercraft papercraft-edge" ] || fail "papercraft must be on papercraft and papercraft-edge only, got '$(nets papercraft)'"
[ "$(nets https-proxy | tr ' ' '\n' | grep -c '^papercraft$' || true)" = 0 ] || fail "Caddy must not join the internal papercraft network"
[ "$(nets https-proxy | tr ' ' '\n' | grep -c '^papercraft-edge$' || true)" = 1 ] || fail "Caddy must be on papercraft-edge to reach the generator's public pages"
[ "$(py "a=s['papercraft']['environment'].get('PAPERCRAFT_API_TOKEN','');b=s['nine-gage']['environment'].get('PAPERCRAFT_API_TOKEN','');print(1 if len(a)>=32 and a==b else 0)")" = 1 ] \
	|| fail "env/papercraft.env needs a PAPERCRAFT_API_TOKEN of 32+ characters, the same for both (bin/init-secrets.sh)"
[ "$(py "print(s['nine-gage']['environment'].get('PAPERCRAFT_URL',''))")" = http://papercraft:8086 ] || fail "nine-gage PAPERCRAFT_URL must be http://papercraft:8086"
# The terminal: CI image, no host port, only Caddy reaches it, its own cookie key, the same handoff key as production.
case "$(py "print('' if 'build' in s['terminal'] else s['terminal'].get('image',''))")" in
	ghcr.io/ueemon/nine-gage-terminal:?*) ;;
	*) fail "terminal must run ghcr.io/ueemon/nine-gage-terminal:<tag> without build" ;;
esac
[ "$(py "print(len(s['terminal'].get('ports') or []))")" = 0 ] || fail "terminal must not publish host ports"
[ "$(nets terminal)" = terminal-edge ] || fail "terminal must be on terminal-edge only, got '$(nets terminal)'"
[ "$(py "e=s['terminal']['environment'];print(e.get('NODE_ENV'),e.get('TERMINAL_DATA_DIR'))")" = "production /data" ] || fail "terminal needs NODE_ENV=production and TERMINAL_DATA_DIR=/data"
[ "$(py "print(1 if len(s['terminal']['environment'].get('TERMINAL_SESSION_SECRET',''))>=32 else 0)")" = 1 ] || fail "env/terminal.env needs a TERMINAL_SESSION_SECRET of 32+ characters (bin/init-secrets.sh)"
[ "$(py "a=s['terminal']['environment'].get('SENROLAB_TERMINAL_SECRET','');b=s['nine-gage']['environment'].get('SENROLAB_TERMINAL_SECRET','');print(1 if len(a)>=32 and a==b else 0)")" = 1 ] \
	|| fail "env/terminal-link.env needs a SENROLAB_TERMINAL_SECRET of 32+ characters, the same for terminal and nine-gage (bin/init-secrets.sh)"
domain=$(py "print(s['https-proxy']['environment']['NINEGAGE_DOMAIN'])")
[ "$(py "print(s['terminal']['environment'].get('SENROLAB_URL',''))")" = "https://platform.$domain" ] || fail "terminal SENROLAB_URL must be https://platform.<NINEGAGE_DOMAIN>"
[ "$(py "print(s['nine-gage']['environment'].get('SENROLAB_TERMINAL_URL',''))")" = "https://terminal.$domain" ] || fail "nine-gage SENROLAB_TERMINAL_URL must be https://terminal.<NINEGAGE_DOMAIN>"
[ "$(py "print(s['nine-gage']['environment'].get('PAPERCRAFT_PUBLIC_URL',''))")" = "https://papercraft.$domain" ] || fail "nine-gage PAPERCRAFT_PUBLIC_URL must be https://papercraft.<NINEGAGE_DOMAIN>"
grep -q '^papercraft\.{\$NINEGAGE_DOMAIN}' caddy/Caddyfile && grep -q '@papercraft_public path /s/\* /health' caddy/Caddyfile \
	|| fail "caddy/Caddyfile must publish only /s/* and /health of the papercraft generator"
grep -q "script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval';" caddy/Caddyfile \
	|| fail "caddy/Caddyfile must allow 'wasm-unsafe-eval' in script-src (RTM vehicle scripts and Blender models need WebAssembly)"
[ "$(py "print(s['nine-gage-staging']['environment'].get('SENROLAB_TERMINAL_SECRET',''))")" = "" ] || fail "staging must not hold the terminal's handoff key"
[ "$(nets https-proxy | tr ' ' '\n' | grep -c '^terminal-edge$' || true)" = 1 ] || fail "Caddy must be on terminal-edge to reach the terminal"
# The train depot: the same rules as the terminal, with its own keys (not the terminal's).
case "$(py "print('' if 'build' in s['depot'] else s['depot'].get('image',''))")" in
	ghcr.io/ueemon/nine-gage-depot:?*) ;;
	*) fail "depot must run ghcr.io/ueemon/nine-gage-depot:<tag> without build" ;;
esac
[ "$(py "print(len(s['depot'].get('ports') or []))")" = 0 ] || fail "depot must not publish host ports"
[ "$(nets depot)" = depot-edge ] || fail "depot must be on depot-edge only, got '$(nets depot)'"
[ "$(py "e=s['depot']['environment'];print(e.get('NODE_ENV'),e.get('DEPOT_DATA_DIR'))")" = "production /data" ] || fail "depot needs NODE_ENV=production and DEPOT_DATA_DIR=/data"
[ "$(py "print(1 if len(s['depot']['environment'].get('DEPOT_SESSION_SECRET',''))>=32 else 0)")" = 1 ] || fail "env/depot.env needs a DEPOT_SESSION_SECRET of 32+ characters (bin/init-secrets.sh)"
[ "$(py "a=s['depot']['environment'].get('SENROLAB_DEPOT_SECRET','');b=s['nine-gage']['environment'].get('SENROLAB_DEPOT_SECRET','');t=s['nine-gage']['environment'].get('SENROLAB_TERMINAL_SECRET','');print(1 if len(a)>=32 and a==b and a!=t else 0)")" = 1 ] \
	|| fail "env/depot-link.env needs a SENROLAB_DEPOT_SECRET of 32+ characters, the same for depot and nine-gage and not the terminal's (bin/init-secrets.sh)"
[ "$(py "print(s['depot']['environment'].get('SENROLAB_URL',''))")" = "https://platform.$domain" ] || fail "depot SENROLAB_URL must be https://platform.<NINEGAGE_DOMAIN>"
[ "$(py "print(s['nine-gage']['environment'].get('SENROLAB_DEPOT_URL',''))")" = "https://depot.$domain" ] || fail "nine-gage SENROLAB_DEPOT_URL must be https://depot.<NINEGAGE_DOMAIN>"
[ "$(py "print(s['nine-gage-staging']['environment'].get('SENROLAB_DEPOT_SECRET',''))")" = "" ] || fail "staging must not hold the depot's handoff key"
[ "$(nets https-proxy | tr ' ' '\n' | grep -c '^depot-edge$' || true)" = 1 ] || fail "Caddy must be on depot-edge to reach the depot"
# Caddy's staging password (docker compose config prints each $ as $$).
[ "$(py "h=s['https-proxy']['environment'].get('NINEGAGE_STAGING_PASSWORD_HASH','').replace('\$\$','\$');print(1 if h.startswith('\$2') and len(h)>50 else 0)")" = 1 ] \
	|| fail "env/staging-auth.env needs NINEGAGE_STAGING_PASSWORD_HASH (bin/init-secrets.sh)"
echo "config OK"
