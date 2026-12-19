#!/usr/bin/env bash
# Banco de scripts/asc-preflight.sh: el chequeo de SENTRY_DSN (2026-12-18).
#
#   bash qa/scripts/asc-preflight-test.sh
#
# Monta .xcarchive de mentira (solo el Info.plist) y un repo de mentira con el fichero de paridad de
# iCloud vacío, para que lo único que decida sea el DSN. No compila ni usa el simulador. El DSN es un
# marcador inventado: nunca el de verdad.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
PREFLIGHT="$AQUI/../../scripts/asc-preflight.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fallos=0
ok()  { echo "ok   $1"; }
mal() { echo "MAL  $1${2:+ — $2}"; fallos=$((fallos + 1)); }

# Repo de mentira: el preflight busca la paridad relativa a sí mismo.
mkdir -p "$T/repo/scripts" "$T/repo/YalaTests/CloudSync"
cp "$PREFLIGHT" "$T/repo/scripts/"
printf '    static let pendingProductionDeploy: [String: Set<String>] = [:]\n' \
  > "$T/repo/YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift"

# archivo <nombre> [dsn]: sin segundo argumento, el Info.plist no lleva la clave.
archivo() {
  local d="$T/$1.xcarchive/Products/Applications/Yala.app"
  mkdir -p "$d"
  plutil -create xml1 "$d/Info.plist"
  [ "$#" -ge 2 ] && plutil -insert SENTRY_DSN -string "$2" "$d/Info.plist"
  echo "$T/$1.xcarchive"
}

# caso <descripción> <salida esperada> <archivo>
caso() {
  local sal
  sal=$(bash "$T/repo/scripts/asc-preflight.sh" "$3" 2>&1); local ex=$?
  if [ "$ex" = "$2" ]; then ok "$1"; else mal "$1" "salió $ex, esperaba $2"; fi
  if printf '%s' "$sal" | grep -q 'abcdef0123456789'; then mal "$1: imprimió el DSN"; fi
}

BUENO='https://abcdef0123456789@o0.ingest.us.sentry.io/0'
caso "1 DSN correcto pasa"                     0 "$(archivo bueno "$BUENO")"
caso "2 DSN vacío (plantilla) frena"           1 "$(archivo vacio '')"
caso "3 sin la clave frena"                    1 "$(archivo sinclave)"
caso "4 \$(SENTRY_DSN) sin sustituir frena"    1 "$(archivo sinsustituir '$(SENTRY_DSN)')"
caso "5 DSN cortado por el // frena"           1 "$(archivo cortado 'https:')"
caso "6 solo espacios frena"                   1 "$(archivo espacios '   ')"
caso "7 DSN con espacios alrededor pasa"       0 "$(archivo rodeado "  $BUENO ")"

# El mensaje dice qué mirar.
sal=$(bash "$T/repo/scripts/asc-preflight.sh" "$T/vacio.xcarchive" 2>&1)
if printf '%s' "$sal" | grep -q 'SENTRY_DSN vacío o inválido'; then ok "8 el mensaje nombra SENTRY_DSN"; else mal "8 el mensaje nombra SENTRY_DSN"; fi

if [ "$fallos" -eq 0 ]; then echo "asc-preflight-test: todo bien"; else echo "asc-preflight-test: $fallos fallo(s)"; exit 1; fi
