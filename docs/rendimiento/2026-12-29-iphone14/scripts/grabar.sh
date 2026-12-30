#!/usr/bin/env bash
# Graba tramos de la ruta con Instruments (Animation Hitches, solo el proceso de Yala Dev) en el iPhone 14 de QA.
# Uso: grabar.sh <carpeta> <prefijo> <tramo> [tramo…]
# Solo Yala (--attach, que con iOS 27.2.1 funciona): 237 MB y 64 s por tramo, frente a 634 MB y 220 s con todos los
# procesos, y mismas medidas (29-dic-2026). La app tiene que estar abierta (lanzar.sh).
set -uo pipefail
DIR=$1; PRE=$2; shift 2
UDID=00008110-001A35A6267A401E
AQUI=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$DIR"
pid_yala() { local ruta; ruta=$(xcrun devicectl device info apps --device "$UDID" --bundle-id com.jurgenschmidt.yala.dev --json-output /dev/stdout --quiet 2>/dev/null | grep -oE 'Application/[0-9A-F-]{36}' | head -1)
  xcrun devicectl device info processes --device "$UDID" 2>/dev/null | grep "$ruta/Yala.app/Yala " | awk '{print $1}' | head -1; }
CLI="/Applications/Device MCP.app/Contents/MacOS/device-mcp-cli"
TMPI=$(getconf DARWIN_USER_TEMP_DIR)
limpiar_ktrace() { find "$TMPI" -maxdepth 1 -type f -name 'instruments*.ktrace' -newer "$1" -exec rm {} \;; }  # xctrace deja 1-3 GB por traza y no los borra (66 GB el 29-dic)
termico() { xcrun xctrace export --input "$1" --xpath '/trace-toc/run[@number="1"]/data/table[@schema="device-thermal-state-intervals"]' 2>/dev/null | grep -oE 'fmt="(Nominal|Fair|Serious|Critical)"' | cut -d'"' -f2 | sort -u | paste -sd, -; }
condiciones() {  # hora, cable o Wi-Fi, y batería: van junto a cada cifra
  local red bat; red=wifi; ioreg -p IOUSB -w0 | grep -q iPhone && red=cable
  bat=$("$CLI" battery --device "$UDID" --no-launch 2>/dev/null | head -1)
  printf '{"hora":"%s","conexion":"%s","bateria":"%s"}\n' "$(date +%H:%M:%S)" "$red" "$bat"
}
for t in "$@"; do
  lim=$(python3 "$AQUI/ruta.py" --limite "$t"); n="$DIR/$PRE-$t"
  [[ -e $n.trace ]] && { echo "ya existe $n.trace"; continue; }
  python3 "$AQUI/ruta.py" --previa "$t"     # lo que hay que tener abierto antes de grabar (nada, casi siempre)
  P=$(pid_yala); [[ -z $P ]] && { echo "$t: Yala Dev no está abierta"; exit 1; }
  condiciones >"$n.condiciones.json"
  xcrun xctrace record --template "${PLANTILLA:-Animation Hitches}" --device "$UDID" --attach "$P" --time-limit "$(( lim + ${ESPERA:-0} ))s" \
    --output "$n.trace" >"$n.log" 2>&1 & pid=$!
  for _ in $(seq 1 120); do grep -q "Ctrl-C to stop" "$n.log" 2>/dev/null && break; kill -0 $pid 2>/dev/null || break; sleep 0.5; done
  if ! grep -q "Ctrl-C to stop" "$n.log"; then echo "$t: NO GRABÓ · $(tail -1 "$n.log")"; kill $pid 2>/dev/null; continue; fi
  sleep "${ESPERA:-0.5}"      # con PLANTILLA=SwiftUI, 16: tarda ~12 s en engancharse y la app no atiende toques
  python3 "$AQUI/ruta.py" "$t" "$n.marcas.json" >/dev/null
  s=0; while kill -0 $pid 2>/dev/null; do sleep 1; s=$((s+1)); (( s > lim + 240 )) && { kill -INT $pid; sleep 8; kill -TERM $pid 2>/dev/null; echo "$t: colgado al guardar"; break; }; done
  limpiar_ktrace "$n.condiciones.json"
  echo "$(date +%H:%M:%S) $PRE-$t: $(tail -1 "$n.log" | cut -c1-120) · térmico: $(termico "$n.trace")"
  if termico "$n.trace" | grep -qE "Serious|Critical"; then   # a 30 cuadros por el calor no se mide nada: a enfriar
    "$CLI" press home --device "$UDID" --no-launch >/dev/null; sleep "${ENFRIAR:-240}"
    REANUDAR=1 "$AQUI/lanzar.sh" "${MODO:-con}" ${EXTRA:-} >/dev/null 2>&1; sleep 6
  fi
done
