#!/usr/bin/env bash
# Analiza todas las trazas de una fase: analizar_fase.sh <carpeta-de-trazas> <fase> → <fase>-<tramo>.json y resumen
set -uo pipefail
DIR=$1; FASE=$2; AQUI=$(cd "$(dirname "$0")" && pwd)
for m in "$DIR"/"$FASE"-*.marcas.json; do
  n=$(basename "$m" .marcas.json)
  [[ -d "$DIR/$n.trace" ]] || continue
  echo "== $n"
  python3 "$AQUI/analizar.py" "$DIR/$n.trace" "$m" "$DIR/$n.json" | sed -n '1,40p'
done
