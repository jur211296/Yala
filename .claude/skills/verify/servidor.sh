#!/bin/bash
# servidor.sh — comprueba una zona de servidor de Yala en local: tipos, pruebas, arranque y sondas HTTP.
#
#   bash .claude/skills/verify/servidor.sh <sitio|webapp|gateway|mcp> [--abierto]
#
# Arranca el Worker que se despliega (`wrangler dev`), no un servidor de desarrollo aparte. Todo es local: puerto
# libre, estado en una carpeta temporal, secretos de mentira y registro de Workers propio, para que dos sesiones a la
# vez no se crucen.
#
# Se apaga el GRUPO de procesos entero: matar solo a `wrangler` deja vivo a `workerd` con el puerto tomado, y la
# corrida siguiente sondea el código viejo sin dar ningún error (medido el 2026-12-24).
#
# --abierto: deja el Worker encendido y dice la URL y cómo apagarlo.
# Exit: 0 = todo bien · 1 = algo falló (la línea ✗ dice qué) · 2 = uso.
set -u
set -m

ZONA="${1:-}"; ABIERTO="${2:-}"
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
case "$ZONA" in
  sitio) DIR="$RAIZ/Web" ;;
  webapp|gateway|mcp) DIR="$RAIZ/$ZONA" ;;
  *) echo "uso: servidor.sh <sitio|webapp|gateway|mcp> [--abierto]" >&2; exit 2 ;;
esac
[ -z "$ABIERTO" ] || [ "$ABIERTO" = "--abierto" ] || { echo "opción desconocida: $ABIERTO" >&2; exit 2; }
cd "$DIR" || exit 2

TMP="$(mktemp -d -t yala-verify)"
LOG="$TMP/servidor.log"
PID=""
FALLOS=0

apagar() {
  if [ -n "$PID" ]; then kill -TERM -- "-$PID" 2>/dev/null; wait "$PID" 2>/dev/null; fi
}
trap apagar EXIT
trap 'exit 1' INT TERM

paso() {   # paso "<qué>" comando…  — corta a la primera: con esto en rojo, sondear no informa de nada
  local que="$1"; shift
  if "$@" > "$TMP/paso.log" 2>&1; then echo "✓ $que"; else
    echo "✗ $que"; tail -40 "$TMP/paso.log"; exit 1
  fi
}

sonda() {  # sonda "<qué debe pasar>" MÉTODO ruta código "<texto que debe traer, cabeceras incluidas>" [args de curl]
  local que="$1" metodo="$2" ruta="$3" codigo="$4" texto="$5"; shift 5
  local r estado
  r="$(curl -s -i -m 15 -X "$metodo" "$@" "$URL$ruta" 2>&1)"
  estado="$(printf '%s\n' "$r" | awk 'NR==1 {print $2}')"
  if [ "$estado" = "$codigo" ] && { [ -z "$texto" ] || printf '%s' "$r" | grep -qiF -- "$texto"; }; then
    echo "✓ $que"
  else
    FALLOS=$((FALLOS + 1))
    echo "✗ $que — esperaba $codigo${texto:+ con «${texto}»}, salió ${estado:-sin respuesta}"
    printf '%s\n' "$r" | tail -3 | cut -c1-300
  fi
}

[ -d node_modules ] || paso "dependencias (npm ci)" npm ci --no-audit --no-fund

VARS=()
case "$ZONA" in
  sitio)
    paso "compila" npm run build ;;
  webapp)
    paso "tipos" npm run typecheck
    paso "pruebas" npm test
    paso "compila" npm run build
    # La clave de Turnstile es la de prueba que publica Cloudflare (siempre pasa).
    VARS=(--var SUPABASE_OAUTH_CLIENT_SECRET:local --var TURNSTILE_SECRET_KEY:1x0000000000000000000000000000000AA) ;;
  gateway)
    paso "tipos" npm run typecheck
    paso "pruebas" npm test
    paso "migraciones D1 desde cero" ./node_modules/.bin/wrangler d1 migrations apply yala-gateway-staging --local --persist-to "$TMP/estado"
    # `enforce` como producción: staging corre en `observe` y deja pasar a quien no manda App Attest.
    VARS=(--var ENFORCE:enforce --var JWT_SIGNING_SECRET:local --var DEV_SHARED_SECRET:local) ;;
  mcp)
    paso "tipos" npm run typecheck
    paso "pruebas" npm test
    VARS=(--var SUPABASE_OAUTH_CLIENT_SECRET:local) ;;
esac

PUERTO="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
URL="http://127.0.0.1:$PUERTO"
WRANGLER_REGISTRY_PATH="$TMP/registro" CI=1 ./node_modules/.bin/wrangler dev --ip 127.0.0.1 --port "$PUERTO" \
  --inspector-port 0 --persist-to "$TMP/estado" ${VARS[@]+"${VARS[@]}"} > "$LOG" 2>&1 &
PID=$!
LISTO=""
for _ in $(seq 1 60); do
  kill -0 "$PID" 2>/dev/null || break
  if curl -s -o /dev/null -m 5 "$URL/"; then LISTO=1; break; fi
  sleep 0.5
done
if [ -z "$LISTO" ]; then echo "✗ el Worker no arranca"; tail -30 "$LOG"; exit 1; fi
echo "✓ arranca"

case "$ZONA" in
  sitio)
    sonda "portada" GET / 200 "<html"
    sonda "privacidad" GET /privacy/ 200 "<html"
    sonda "ayuda, con el correo de contacto" GET /support/ 200 "admin@yala-app.pe"
    sonda "página de invitación" GET /invite 200 "<html"
    sonda "enlaces que abren la app" GET /.well-known/apple-app-site-association 200 "applinks"
    sonda "una página que no existe da 404" GET /no-existe 404 "" ;;
  webapp)
    sonda "la página carga, con su CSP" GET / 200 "content-security-policy"
    sonda "sin sesión no hay datos" GET /api/panel 401 ""
    sonda "sin sesión ni Origin no se apunta nada" POST /api/borradores 403 "" ;;
  gateway)
    sonda "salud, con App Attest exigido" GET /healthz 200 '"enforce":"enforce"'
    sonda "configuración de la app" GET /config 200 '"flags"'
    sonda "reto de App Attest" POST /v1/attest/challenge 200 '"challenge"'
    sonda "IA sin App Attest: rechazada" POST /v1/chat/completions 401 "yala_attest_required" -H 'content-type: application/json' -d '{}'
    sonda "tasas sin App Attest: rechazadas" GET /rates/live 401 "yala_attest_required"
    sonda "grupos sin sesión: rechazado" GET /groups/pull 401 "yala_attest_required"
    RETO="$(curl -s -m 15 -X POST "$URL/v1/attest/challenge" | python3 -c 'import json, sys; print(json.load(sys.stdin)["challenge"])' 2>/dev/null)"
    sonda "un teléfono sin registrar: rechazado tras mirar en D1" POST /v1/attest/assert 401 "yala_attest_unknown_key" \
      -H 'content-type: application/json' -d "{\"keyId\":\"verify\",\"assertion\":\"eA==\",\"challenge\":\"$RETO\"}"
    TOKEN="$(curl -s -m 15 -X POST -H 'X-Yala-Dev-Secret: local' "$URL/v1/attest/dev" | python3 -c 'import json, sys; print(json.load(sys.stdin)["sessionToken"])' 2>/dev/null)"
    sonda "con sesión de prueba, el chat atiende y pide un cuerpo válido" POST /v1/chat/completions 400 "yala_bad_request" -H "Authorization: Bearer $TOKEN" -d '{}'
    sonda "borrar la cuenta sin sesión: rechazado" POST /account/delete 401 "yala_attest_required" ;;
  mcp)
    sonda "portada del conector" GET / 200 "Yala MCP"
    sonda "metadatos OAuth" GET /.well-known/oauth-authorization-server 200 '"token_endpoint"'
    sonda "/mcp sin token: rechazado y dice cómo entrar" POST /mcp 401 "WWW-Authenticate"
    sonda "/mcp con un token falso: rechazado" POST /mcp 401 "" -H 'Authorization: Bearer falso'
    sonda "«Conecta tu IA» sin sesión: rechazado" GET /connections 401 "" ;;
esac

if [ "$FALLOS" -gt 0 ]; then
  echo "✗ $ZONA: $FALLOS sonda(s) en rojo. Log del Worker: $LOG"
  exit 1
fi
echo "✓ $ZONA en verde"
if [ "$ABIERTO" = "--abierto" ]; then
  echo "Encendido en $URL · log: $LOG · apágalo con: kill -TERM -- -$PID"
  trap - EXIT
  disown "$PID"
fi
