#!/usr/bin/env bash
# Prepara el simulador del runner EN SEGUNDO PLANO mientras el job hace otra cosa (restaurar la
# caché, bajar el build), y lo recoge cuando hace falta. Envuelve a `ci-simulador.sh`, que sigue
# siendo quien decide qué simulador y con qué runtime.
#
#   bash qa/scripts/ci-simulador-fondo.sh lanzar [--arrancar]
#   bash qa/scripts/ci-simulador-fondo.sh esperar [--tope SEGUNDOS]
#   bash qa/scripts/ci-simulador-fondo.sh otro     # tras un corte sin pruebas: otro runtime (2026-12-17)
#   bash qa/scripts/ci-simulador-fondo.sh udid     # el simulador en uso (cambia tras `otro`)
#   bash qa/scripts/ci-simulador-fondo.sh foto     # qué ocupa la máquina ahora
#
# POR QUÉ (2026-11-21, auditoría de tiempos del CI). El paso «Simulador del runner» tardaba de
# segundos a más de 2 min (89-139 s en las tandas de UI del 20-nov: CoreSimulator cargando), y
# luego el primer `xcodebuild test` pagaba además el arranque del device. Los dos esperaban en
# serie delante de los tests. Ahora corren a la vez que la descarga del build o que la caché.
#
# `lanzar` corre `ci-simulador.sh` con sus salidas a ficheros propios y, con `--arrancar`, arranca
# después el device (`simctl boot` + `bootstatus`). Un arranque fallido NO es un error: el primer
# `xcodebuild test` lo arranca él, como antes de este script. `esperar` espera, imprime el log (las
# anotaciones `::warning` de `ci-simulador.sh` salen en este paso), copia sus salidas (`udid`,
# `runtime`) y su resumen a los del paso, y sale con el código de `ci-simulador.sh`.
#
# FALLA CERRADO: `esperar` sin `lanzar`, un `ci-simulador.sh` que muere sin código o que pasa del
# tope, salen en rojo. Sin `udid` no hay nada que probar.
#
# `CI_SIMULADOR` cambia el script envuelto y `SIM_FONDO_DIR` el directorio de estado; los usa el
# banco (`ci-simulador-fondo-test.sh`). Las variables de `ci-simulador.sh` (`SIM_HASTA_SDK`…) pasan.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="${CI_SIMULADOR:-$AQUI/ci-simulador.sh}"
DIR="${SIM_FONDO_DIR:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/sim-fondo}"

uso() { echo "uso: bash qa/scripts/ci-simulador-fondo.sh lanzar [--arrancar] | esperar [--tope S] | otro | udid | foto" >&2; exit 2; }

# Con SIM_ALIGERAR=1, sin los servicios de iOS que Yala no usa; hay que hacerlo antes del primer arranque.
aligerar() { [ "${SIM_ALIGERAR:-}" != 1 ] || [ -z "$1" ] || bash "$AQUI/ci-simulador-aligerar.sh" "$1"; }

lanzar() {
  local arrancar=no
  [ "${1:-}" = "--arrancar" ] && arrancar=si
  rm -rf "$DIR"; mkdir -p "$DIR" || { echo "ci-simulador-fondo: no puedo crear $DIR" >&2; exit 1; }
  (
    GITHUB_OUTPUT="$DIR/salidas" GITHUB_STEP_SUMMARY="$DIR/resumen" bash "$SCRIPT" > "$DIR/log" 2>&1 < /dev/null
    rc=$?
    udid=$(sed -n 's/^udid=//p' "$DIR/salidas" 2>/dev/null | tail -1)
    [ "$rc" != 0 ] || aligerar "$udid" >> "$DIR/log" 2>&1
    if [ "$rc" = 0 ] && [ "$arrancar" = si ]; then
      t0=$(date +%s)
      if [ -n "$udid" ] && xcrun simctl boot "$udid" >> "$DIR/log" 2>&1 \
         && xcrun simctl bootstatus "$udid" >> "$DIR/log" 2>&1; then
        echo "ci-simulador-fondo: device $udid arrancado en $(( $(date +%s) - t0 )) s" >> "$DIR/log"
      else
        echo "::warning title=Simulador sin arrancar::No se pudo arrancar $udid por adelantado; lo arrancará el primer test." >> "$DIR/log"
      fi
    fi
    echo "$rc" > "$DIR/rc"
  ) > /dev/null 2>&1 < /dev/null &
  echo "$!" > "$DIR/pid"
  echo "ci-simulador-fondo: preparando el simulador en segundo plano (pid $!, arrancar: $arrancar)"
}

esperar() {
  local tope=1500 pid desde rc
  [ "${1:-}" = "--tope" ] && tope="${2:?--tope necesita segundos}"
  if [ ! -f "$DIR/pid" ]; then
    echo "::error title=Simulador del runner::No se lanzó la preparación (falta $DIR/pid)."
    exit 1
  fi
  pid=$(cat "$DIR/pid"); desde=$(date +%s)
  while [ ! -f "$DIR/rc" ] && kill -0 "$pid" 2>/dev/null && [ $(( $(date +%s) - desde )) -lt "$tope" ]; do
    sleep 1
  done
  [ -f "$DIR/rc" ] || sleep 1
  cat "$DIR/log" 2>/dev/null
  if [ -f "$DIR/rc" ]; then
    rc=$(tr -dc '0-9' < "$DIR/rc"); rc=${rc:-1}
  elif kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null
    echo "::error title=Simulador del runner::La preparación pasó del tope de ${tope} s."; exit 1
  else
    echo "::error title=Simulador del runner::La preparación murió sin código de salida."; exit 1
  fi
  echo "ci-simulador-fondo: listo tras esperar $(( $(date +%s) - desde )) s (código $rc)"
  [ -f "$DIR/salidas" ] && [ -n "${GITHUB_OUTPUT:-}" ] && cat "$DIR/salidas" >> "$GITHUB_OUTPUT"
  [ -f "$DIR/resumen" ] && [ -n "${GITHUB_STEP_SUMMARY:-}" ] && cat "$DIR/resumen" >> "$GITHUB_STEP_SUMMARY"
  exit "$rc"
}

# `otro` cambia de simulador tras una vuelta cortada sin pruebas: apaga el que había, prepara uno en
# OTRO runtime y lo arranca. Imprime `udid=…` en la última línea (lo lee `ci-reintentar-rojos.sh
# --tras-corte`). Si no hay otro runtime, reinicia el mismo device y no imprime nada: se reintenta ahí.
otro() {
  local viejo rt udid sal
  viejo=$(sed -n 's/^udid=//p' "$DIR/salidas" 2>/dev/null | tail -1)
  # Todos los que ya se usaron: un segundo corte no vuelve al primero.
  rt=$(sed -n 's/^runtime_id=//p' "$DIR/salidas" 2>/dev/null | sort -u | paste -sd ' ' -)
  [ -n "$viejo" ] && [ -n "$rt" ] || { echo "ci-simulador-fondo: no sé qué simulador había (falta $DIR/salidas)"; exit 1; }
  xcrun simctl shutdown "$viejo" 2>&1
  sal=$(mktemp)
  if SIM_INTENTOS="${SIM_INTENTOS:-2}" SIM_DESCARGA_TRAS=99 SIM_EXCLUIR="${SIM_EXCLUIR:-} $rt" \
       GITHUB_OUTPUT="$sal" GITHUB_STEP_SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/null}" bash "$SCRIPT" < /dev/null 2>&1; then
    udid=$(sed -n 's/^udid=//p' "$sal" | tail -1)
    aligerar "$udid"
    cat "$sal" >> "$DIR/salidas"
  else
    echo "ci-simulador-fondo: no hay otro runtime que sirva; se reinicia $viejo"
  fi
  rm -f "$sal"
  xcrun simctl boot "${udid:-$viejo}" 2>&1 && xcrun simctl bootstatus "${udid:-$viejo}" > /dev/null 2>&1
  [ -z "${udid:-}" ] || echo "udid=$udid"
}

# Una foto de la máquina: carga, memoria y quién ocupa la CPU. Va al log cuando una vuelta se corta,
# que es lo que faltó el 17-dic para ver que se la comía el núcleo. `top -l 2` porque su primera
# muestra trae la media desde el arranque.
foto() {
  echo "── la máquina a las $(date -u +%H:%M:%SZ) · carga $(sysctl -n vm.loadavg) · $(sysctl -n vm.swapusage)"
  top -l 2 -s 2 -n 12 -o cpu -stats pid,command,cpu,mem,state 2>/dev/null \
    | awk '/^Processes:/ {v++} v == 2 && /^(CPU usage|PhysMem|Disks|[0-9]+[*+-]? )/'
}

case "${1:-}" in
  foto)    foto ;;
  otro)    otro ;;
  udid)    sed -n 's/^udid=//p' "$DIR/salidas" | tail -1 | grep . ;;
  lanzar)  shift; lanzar "$@" ;;
  esperar) shift; esperar "$@" ;;
  *) uso ;;
esac
