#!/usr/bin/env bash
# Graba un tramo de la ruta con Instruments en el iPhone 14 (todos los procesos: sirve con la build de TestFlight).
#
# Uso: medir.sh <antes|despues> <tramo|reposo|todo> <carpeta-de-trazas>
#   <tramo>: uno de `ruta.py --lista`, con Animation Hitches (cps, congelamientos, hilo principal).
#   reposo:  ~6 min en el Panel sin tocar el teléfono, en 5 trazas de 60 s con Activity Monitor + Thermal State (CPU y
#            calor). Una sola de 300 s se colgó al guardar (5-dic-2026) y no se pudo leer.
#   todo:    todos los tramos en orden y después el reposo.
#
# Cada tramo deja <fase>-<tramo>.trace, .marcas.json y .log. Una traza pesa ~30 MB por segundo: no van al repo.
# Por qué tramos cortos: en «todos los procesos», una traza de 70 s con tres instrumentos guardó solo 28 s y una de
# 120 s se colgó al guardar (medido el 5-dic-2026). Con Animation Hitches solo y < 30 s, la traza sale entera.
set -uo pipefail
FASE=$1; QUE=$2; DIR=$3
UDID=00008110-001A35A6267A401E
AQUI=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$DIR"

grabar() {  # grabar <nombre> <límite_s> <plantilla> [instrumento extra]
  local nombre=$1 lim=$2 plantilla=$3 extra=${4:-}
  local trace="$DIR/$FASE-$nombre.trace" log="$DIR/$FASE-$nombre.log" marcas="$DIR/$FASE-$nombre.marcas.json"
  local args=(record --template "$plantilla" --device "$UDID" --all-processes --time-limit "${lim}s" --output "$trace")
  [[ -n $extra ]] && args+=(--instrument "$extra")
  [[ -e $trace ]] && mv "$trace" "$trace.viejo-$(date +%H%M%S)"  # xctrace no escribe sobre una traza que ya existe
  xcrun xctrace "${args[@]}" >"$log" 2>&1 &
  local pid=$!
  for _ in $(seq 1 60); do grep -q "Ctrl-C to stop" "$log" 2>/dev/null && break; sleep 0.5; done
  sleep 1.5
  if [[ $nombre == reposo* ]]; then
    python3 -c "import json,time; json.dump([{'t':time.time(),'evento':'reposo'}],open('$marcas','w'))"
  else
    python3 "$AQUI/ruta.py" "$nombre" "$marcas"
  fi
  # Guardar no debería pasar de 3 min; si se cuelga, se corta y se avisa.
  local n=0
  while kill -0 $pid 2>/dev/null; do
    sleep 2; n=$((n + 2))
    if (( n > lim + 180 )); then kill -INT $pid; sleep 10; kill -TERM $pid 2>/dev/null; echo "AVISO: $nombre colgado al guardar" >&2; break; fi
  done
  echo "$nombre: $(tail -1 "$log")"
}

tramo() {
  local nombre=$1
  grabar "$nombre" "$(python3 "$AQUI/ruta.py" --limite "$nombre")" "Animation Hitches"
}

reposo() {
  for i in 1 2 3 4 5; do grabar "reposo-$i" 60 "Activity Monitor" "Thermal State"; done
}

case $QUE in
  reposo) reposo ;;
  todo)
    for t in $(python3 "$AQUI/ruta.py" --lista); do tramo "$t"; done
    reposo ;;
  *) tramo "$QUE" ;;
esac
