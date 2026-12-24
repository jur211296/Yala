#!/usr/bin/env bash
# Corre las N tandas de los unit A LA VEZ en UN SOLO Mac, cada una en su propio simulador.
#
#   bash qa/scripts/ci-unit-paralelo.sh lanzar <N>     # crea los N simuladores en segundo plano, sin arrancarlos
#   bash qa/scripts/ci-unit-paralelo.sh esperar        # los recoge: su log, `udid` y `runtime` del primero
#   bash qa/scripts/ci-unit-paralelo.sh arrancar <N>   # los arranca, a la vez (después de compilar)
#   bash qa/scripts/ci-unit-paralelo.sh correr <N> [--cuarentena F] -- <comunes de xcodebuild>
#   bash qa/scripts/ci-unit-paralelo.sh udid <k>       # el simulador en uso de la tanda k
#
# POR QUÉ (2026-12-24, YAL-738). Hasta ese día cada PR pedía CUATRO Mac a GitHub: uno para compilar y,
# cuando acababa, tres para las tandas. Del 22 al 24-dic GitHub no dio máquina al 47 % de los jobs que la
# pidieron (falta de Mac en su lado: actions/runner-images#15291), y a cada máquina que sí llegó hubo que
# esperarla 11-42 min de mediana. Con cuatro peticiones, un PR salía entero a la primera ~1 de cada 12
# veces, y una tanda sin máquina esperaba a las otras antes de relanzarse. Con un Mac se pide una vez.
#
# Las pruebas corren en serie DENTRO de cada proceso (`-parallel-testing-enabled NO`, como siempre: sus
# suites comparten estado y no admiten otra cosa), así que una tanda usa un núcleo y el runner tiene tres.
# Lo que va a la vez son procesos distintos en simuladores distintos: no comparten contenedor,
# UserDefaults ni base de datos.
#
# CADA TANDA ES INDEPENDIENTE: su simulador (`SIM_FONDO_DIR` y nombre propios, así `otro` no le quita el
# suyo a la vecina), su copia de los productos (clon de APFS, sin coste), su `.xcresult`, su log y sus
# reintentos (`ci-reintentar-rojos.sh`, que sigue siendo quien decide qué es un rojo). El reparto es el de
# `ci-unit-tandas.sh`: la última tanda corre «todo menos lo de las otras».
#
# FALLA CERRADO. `correr` sale 0 solo si TODAS las tandas dejaron su código de salida y es 0. Una tanda
# que muere sin escribirlo, o una selección vacía, es rojo. Una tanda en rojo no corta a las otras.
#
# Salidas en `$GITHUB_OUTPUT`: `rojos` (los de todas las tandas, separados por «; »). El log de cada
# tanda sale entero al final, en su grupo, y sus avisos (`::warning`, `::error`) con él.
#
# Variables: PARALELO_DIR (estado), DERIVED (.ddp), y para el banco CI_FONDO, CI_TANDAS, CI_REINTENTAR y XCRUN.
# Banco: qa/scripts/ci-unit-paralelo-test.sh
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
FONDO="${CI_FONDO:-$AQUI/ci-simulador-fondo.sh}"
TANDAS_SH="${CI_TANDAS:-$AQUI/ci-unit-tandas.sh}"
REINTENTAR="${CI_REINTENTAR:-$AQUI/ci-reintentar-rojos.sh}"
XCRUN="${XCRUN:-xcrun}"
DIR="${PARALELO_DIR:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/unit-paralelo}"
DERIVED="${DERIVED:-.ddp}"
SIM_BASE="${SIM_NAME:-iPhone 17 Pro}"
LATIDO="${PARALELO_LATIDO:-60}"

uso() { echo "uso: $0 lanzar N | esperar [--tope S] | arrancar N | correr N [--cuarentena F] -- <comunes> | udid K" >&2; exit 2; }
numero() { case "${1:-}" in ''|*[!0-9]*|0) uso ;; esac; }

fondo() { # fondo <k> <args de ci-simulador-fondo.sh…>
  local k="$1" nombre="$SIM_BASE"; shift
  [ "$k" = 1 ] || nombre="$SIM_BASE - tanda $k"
  SIM_FONDO_DIR="$DIR/sim-$k" SIM_NAME="$nombre" bash "$FONDO" "$@"
}

# Uno detrás de otro a propósito: `ci-simulador.sh` reinicia CoreSimulator si no contesta, y eso tumbaría
# a la vecina que estuviera creando el suyo.
preparar() {
  local n="$1" k
  mkdir -p "$DIR"
  for k in $(seq 1 "$n"); do
    fondo "$k" lanzar || return 1
    GITHUB_OUTPUT="" GITHUB_STEP_SUMMARY="" fondo "$k" esperar || { echo "::error title=Simulador del runner::La tanda $k se quedó sin simulador."; return 1; }
  done
}

lanzar() {
  rm -rf "$DIR"; mkdir -p "$DIR" || { echo "ci-unit-paralelo: no puedo crear $DIR" >&2; return 1; }
  ( preparar "$1" > "$DIR/preparar.log" 2>&1 < /dev/null; echo "$?" > "$DIR/preparar.rc" ) > /dev/null 2>&1 < /dev/null &
  echo "$!" > "$DIR/preparar.pid"
  echo "ci-unit-paralelo: preparando $1 simulador(es) en segundo plano (pid $!)"
}

# Falla cerrado: sin `lanzar`, con la preparación muerta sin código o pasada de tope, sale en rojo.
esperar() {
  local tope=1440 pid desde rc=""
  [ "${1:-}" = "--tope" ] && tope="${2:?--tope necesita segundos}"
  [ -f "$DIR/preparar.pid" ] || { echo "::error title=Simulador del runner::No se lanzó la preparación."; return 1; }
  pid=$(cat "$DIR/preparar.pid"); desde=$(date +%s)
  while [ ! -f "$DIR/preparar.rc" ] && kill -0 "$pid" 2>/dev/null && [ $(( $(date +%s) - desde )) -lt "$tope" ]; do sleep 1; done
  [ -f "$DIR/preparar.rc" ] || sleep 1
  cat "$DIR/preparar.log" 2>/dev/null
  [ -f "$DIR/preparar.rc" ] && rc=$(tr -dc '0-9' < "$DIR/preparar.rc")
  if [ -z "$rc" ]; then
    kill "$pid" 2>/dev/null
    echo "::error title=Simulador del runner::La preparación no terminó (tope ${tope} s) o murió sin código."; return 1
  fi
  echo "ci-unit-paralelo: listos tras esperar $(( $(date +%s) - desde )) s (código $rc)"
  [ -z "${GITHUB_OUTPUT:-}" ] || cat "$DIR/sim-1/salidas" >> "$GITHUB_OUTPUT" 2>/dev/null
  [ -z "${GITHUB_STEP_SUMMARY:-}" ] || cat "$DIR/sim-1/resumen" >> "$GITHUB_STEP_SUMMARY" 2>/dev/null
  return "$rc"
}

# Un arranque fallido no es un error: el primer `xcodebuild` de esa tanda lo intenta otra vez.
arrancar() {
  local n="$1" k udid t0
  t0=$(date +%s)
  for k in $(seq 1 "$n"); do
    udid=$(fondo "$k" udid) || { echo "::error title=Simulador del runner::La tanda $k no tiene simulador."; return 1; }
    ( { "$XCRUN" simctl boot "$udid" && "$XCRUN" simctl bootstatus "$udid"; } > "$DIR/arranque-$k.log" 2>&1 \
        || echo "::warning title=Simulador sin arrancar::Tanda $k: no se pudo arrancar $udid por adelantado." ) &
  done
  wait
  echo "ci-unit-paralelo: $n simulador(es) arrancados en $(( $(date +%s) - t0 )) s"
}

una_tanda() { # una_tanda <k> <n> <cuarentena> <comunes…>; deja su código en $DIR/rc-<k>
  local k="$1" n="$2" cuarentena="$3" sel udid rc d="$DIR/dd-$1"
  shift 3
  sel=$(bash "$TANDAS_SH" "$k" "$n") || { echo "::error title=Reparto::La tanda $k no tiene reparto."; return 1; }
  [ -n "$sel" ] || { echo "::error title=Reparto::La selección de la tanda $k llegó vacía."; return 1; }
  udid=$(fondo "$k" udid) || { echo "::error title=Simulador del runner::La tanda $k no tiene simulador."; return 1; }
  rm -rf "$d"; mkdir -p "$d/Build"
  cp -cR "$DERIVED/Build/Products" "$d/Build/Products" 2>/dev/null \
    || { rm -rf "$d/Build/Products"; cp -R "$DERIVED/Build/Products" "$d/Build/Products"; } \
    || { echo "::error title=Tandas::No pude copiar el build para la tanda $k."; return 1; }
  : > "$DIR/salidas-$k"
  export SIM_FONDO_DIR="$DIR/sim-$k"
  [ "$k" = 1 ] || export SIM_NAME="$SIM_BASE - tanda $k"
  # Un argumento por línea y sin espacios (nombres de tipo): el troceo es el buscado.
  # shellcheck disable=SC2086
  GITHUB_OUTPUT="$DIR/salidas-$k" bash "$REINTENTAR" --vueltas 3 --primera-prueba "${PRIMERA_PRUEBA:-600}" \
    --dir "$DIR/tanda-$k" \
    --al-cortar "bash $FONDO foto" \
    --tras-corte "bash $FONDO otro" \
    ${cuarentena:+--cuarentena "$cuarentena"} -- \
    "$@" -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$d" \
    --- $sel
  rc=$?
  return "$rc"
}

correr() {
  local n="$1" cuarentena="" k rc peor=0 t0 pids="" rojos="" r vivos
  shift
  [ "${1:-}" = "--cuarentena" ] && { cuarentena="${2:?--cuarentena necesita un fichero}"; shift 2; }
  [ "${1:-}" = "--" ] || uso
  shift
  [ $# -gt 0 ] || uso
  mkdir -p "$DIR"; rm -f "$DIR"/rc-* "$DIR"/salidas-* "$DIR"/tanda-*.log
  t0=$(date +%s)
  for k in $(seq 1 "$n"); do
    ( una_tanda "$k" "$n" "$cuarentena" "$@"; echo "$?" > "$DIR/rc-$k" ) > "$DIR/tanda-$k.log" 2>&1 < /dev/null &
    pids="$pids $!"
  done
  # Un latido por minuto: sin él, el log del paso estaría mudo media hora.
  while :; do
    vivos=0
    for k in $pids; do kill -0 "$k" 2>/dev/null && vivos=$((vivos + 1)); done
    [ "$vivos" -gt 0 ] || break
    if [ $(( ($(date +%s) - t0) / LATIDO )) -gt "${latido:-0}" ]; then
      latido=$(( ($(date +%s) - t0) / LATIDO ))
      printf '%4d s · carga %s ·' "$(( $(date +%s) - t0 ))" "$(uptime | sed 's/.*averages*: *//')"
      for k in $(seq 1 "$n"); do
        printf ' tanda %s: %s pruebas%s ·' "$k" "$(grep -cE '^[^ ]? ?.*Test .* (passed|failed) after' "$DIR/tanda-$k.log")" \
          "$([ -f "$DIR/rc-$k" ] && echo " (acabó: $(cat "$DIR/rc-$k"))")"
      done
      echo
    fi
    sleep 2
  done
  wait
  for k in $(seq 1 "$n"); do
    echo "::group::Tanda $k de $n"; cat "$DIR/tanda-$k.log"; echo "::endgroup::"
  done
  for k in $(seq 1 "$n"); do
    rc=$(tr -dc '0-9' < "$DIR/rc-$k" 2>/dev/null)
    if [ -z "$rc" ]; then
      rc=1; echo "::error title=Tandas::La tanda $k murió sin dejar resultado."
    fi
    r=$(sed -n 's/^rojos=//p' "$DIR/salidas-$k" 2>/dev/null | tail -1)
    [ -z "$r" ] || rojos="$rojos${rojos:+; }$r"
    echo "ci-unit-paralelo: tanda $k de $n → exit $rc${r:+ · siguen en rojo: $r}"
    [ "$rc" = 0 ] || peor=1
  done
  [ -z "${GITHUB_OUTPUT:-}" ] || echo "rojos=$rojos" >> "$GITHUB_OUTPUT"
  echo "ci-unit-paralelo: $n tandas en $(( ($(date +%s) - t0) / 60 )) min"
  return "$peor"
}

accion="${1:-}"; [ $# -gt 0 ] && shift
case "$accion" in
  lanzar)   numero "${1:-}"; lanzar "$1" ;;
  esperar)  esperar "$@" ;;
  preparar) numero "${1:-}"; preparar "$1" ;;
  arrancar) numero "${1:-}"; arrancar "$1" ;;
  correr)   numero "${1:-}"; correr "$@" ;;
  udid)     numero "${1:-}"; fondo "$1" udid ;;
  *) uso ;;
esac
