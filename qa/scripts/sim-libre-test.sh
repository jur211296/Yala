#!/bin/bash
# Banco del centinela `sim-libre.sh --vigilar` con corridas envueltas en `timeout`.
#
#   bash qa/scripts/sim-libre-test.sh
#
# **Por qué existe (29-nov-2026).** Con `timeout 1800 xcodebuild … test & echo $!` el PID que
# recibe el centinela es el de `timeout`, y el `xcodebuild` es su hijo. El centinela miraba solo
# ese PID: se quedaba toda la corrida en la fase de cola y al final decía que no había vigilado
# nada. Ahora sigue al PID y a sus descendientes. Los casos generales del centinela (banderas,
# PID que no es un `xcodebuild`, la cola de `sim-lock.sh`) viven en `sim-lock-test.sh`.
#
# **Nada de esto toca el simulador ni compila nada**: el `xcodebuild` es de mentira, un enlace a
# `/bin/sh` con ese nombre (las dos trampas del enlace están explicadas en `sim-lock-test.sh`), y
# el lock de los casos va en un temporal.
#
# `SIM_LIBRE_SH=<ruta>` corre el banco contra otra copia del centinela: sirve para comprobar que
# el banco sale rojo con la versión de antes del arreglo.
#
# Exit: 0 = todos los casos pasan · 1 = alguno falla
set -u

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK_SH="$RAIZ/qa/scripts/sim-lock.sh"
LIBRE_SH="${SIM_LIBRE_SH:-$RAIZ/qa/scripts/sim-libre.sh}"

# Hace cola como `sim-lock-test.sh`: sus `xcodebuild` de mentira los vería el centinela de otra
# sesión que esté corriendo su gate en esta máquina.
if [ "${1:-}" = "--ya-en-cola" ]; then
  shift
else
  exec bash "$LOCK_SH" --timeout 900 -- bash "$0" --ya-en-cola "$@"
fi
unset YALA_SIM_LOCK_HELD

TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
if [ -z "$TIMEOUT_BIN" ]; then
  echo "✘ no hay \`timeout\` ni \`gtimeout\` en el PATH: el caso principal no se puede medir" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/sim-libre-test.XXXXXX")" || { echo "no se pudo crear el temporal" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT
export YALA_SIM_LOCK="$TMP/simulador.lock"
mkdir -p "$TMP/bin"
ln -s /bin/sh "$TMP/bin/xcodebuild"
XB="$TMP/bin/xcodebuild"

PASA=0
FALLA=0
ok()   { PASA=$((PASA + 1)); printf '  ✓ %s\n' "$1"; }
mal()  { FALLA=$((FALLA + 1)); printf '  ✘ %s\n     %s\n' "$1" "${2:-}"; }
caso() { printf '\n▸ %s\n' "$1"; }

# ─────────────────────────────────────────────────────────────────
caso "sin timeout · el PID es el propio xcodebuild"
"$XB" -c 'sleep 4; :' test &
CORRIDA=$!
SALIDA="$(bash "$LIBRE_SH" --vigilar "$CORRIDA" 2>&1)"; CODIGO=$?
wait $CORRIDA 2>/dev/null
[ "$CODIGO" -eq 0 ] && ok "sale 0: estuvo solo" || mal "salió ${CODIGO}, esperaba 0" "$SALIDA"
case "$SALIDA" in
  *"Estuviste solo"*) ok "y lo dice" ;;
  *) mal "no dijo «Estuviste solo»" "$SALIDA" ;;
esac

# ─────────────────────────────────────────────────────────────────
caso "con timeout · el PID es el de timeout y el xcodebuild es su hijo"
"$TIMEOUT_BIN" 60 "$XB" -c 'sleep 4; :' test &
CORRIDA=$!
INICIO=$(date +%s)
SALIDA="$(bash "$LIBRE_SH" --vigilar "$CORRIDA" 2>&1)"; CODIGO=$?
TARDO=$(( $(date +%s) - INICIO ))
wait $CORRIDA 2>/dev/null
[ "$CODIGO" -eq 0 ] && ok "sale 0: reconoce la corrida y estuvo solo" \
                    || mal "salió ${CODIGO}, esperaba 0" "$SALIDA"
case "$SALIDA" in
  *"Estuviste solo"*) ok "y lo dice" ;;
  *) mal "no dijo «Estuviste solo»" "$SALIDA" ;;
esac
case "$SALIDA" in
  *esper*) mal "trató la corrida como si hiciera cola" "su xcodebuild ya corría: no había turno que esperar" ;;
  *) ok "no la confunde con una corrida en cola" ;;
esac
[ "$TARDO" -le 15 ] && ok "termina con la corrida (${TARDO}s)" || mal "tardó ${TARDO}s" "la corrida duraba 4 s"

# ─────────────────────────────────────────────────────────────────
caso "con timeout · sigue cazando a un intruso, y no cuenta a su propio hijo"
"$XB" -c 'sleep 6; :' test &
INTRUSO=$!
sleep 1
"$TIMEOUT_BIN" 60 "$XB" -c 'sleep 3; :' test &
CORRIDA=$!
SALIDA="$(bash "$LIBRE_SH" --vigilar "$CORRIDA" 2>&1)"; CODIGO=$?
wait $CORRIDA 2>/dev/null; wait $INTRUSO 2>/dev/null
[ "$CODIGO" -eq 1 ] && ok "sale 1: hubo otra corrida" || mal "salió ${CODIGO}, esperaba 1" "$SALIDA"
HIJO_CONTADO=0
for pid in $(echo "$SALIDA" | sed -n 's/.*ejecutando tests://p'); do
  [ "$pid" = "$INTRUSO" ] || HIJO_CONTADO=1
done
case "$SALIDA" in
  *"$INTRUSO"*) [ "$HIJO_CONTADO" -eq 0 ] && ok "señala solo al intruso ($INTRUSO)" \
                                          || mal "señaló también a un pid de su propia corrida" "$SALIDA" ;;
  *) mal "no señaló al intruso $INTRUSO" "$SALIDA" ;;
esac

# ─────────────────────────────────────────────────────────────────
caso "con timeout · un timeout que envuelve a sim-lock.sh"
"$TIMEOUT_BIN" 60 bash "$LOCK_SH" --quiet -- "$XB" -c 'sleep 4; :' test &
CORRIDA=$!
SALIDA="$(bash "$LIBRE_SH" --vigilar "$CORRIDA" 2>&1)"; CODIGO=$?
wait $CORRIDA 2>/dev/null
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió ${CODIGO}, esperaba 0" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "con timeout · si el hijo nunca ejecuta tests, no da un ✓"
"$TIMEOUT_BIN" 60 "$XB" -c 'sleep 3; :' build &
CORRIDA=$!
SALIDA="$(bash "$LIBRE_SH" --vigilar "$CORRIDA" 2>&1)"; CODIGO=$?
wait $CORRIDA 2>/dev/null
[ "$CODIGO" -eq 2 ] && ok "sale 2: no vigiló nada y lo dice" || mal "salió ${CODIGO}, esperaba 2" "$SALIDA"

printf '\n%d pasan · %d fallan\n' "$PASA" "$FALLA"
[ "$FALLA" -eq 0 ]
