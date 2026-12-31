#!/usr/bin/env bash
# Mide «antes» y «después» del encargo de fluidez de Presupuestos y Estadísticas (YAL-912) en el iPhone 14 de QA.
# Uso: medir.sh <carpeta con antes/Yala.app y despues/Yala.app> <salida>
# Antes: `python3 ~/.claude/hooks/candado_dispositivo.py estado` y tomar el candado; soltarlo al terminar.
# Por build: instala, siembra 3.100 movimientos y graba 3 veces cada tramo con los scripts del 29-dic-2026. La app se
# relanza en cada vuelta: la primera entrada es la que congelaba. «registros» va delante porque deja puesto «Este mes».
set -euo pipefail
APPS=$1; OUT=$2; UDID=00008110-001A35A6267A401E
BASE=$(cd "$(dirname "$0")/../../2026-12-29-iphone14/scripts" && pwd)
mkdir -p "$OUT"
for v in antes despues; do
  xcrun devicectl device install app --device "$UDID" "$APPS/$v/Yala.app" >/dev/null
  "$BASE/lanzar.sh" con -uitest-reset -uitest-seed-volumen; sleep 60
  for i in 1 2 3; do
    "$BASE/lanzar.sh" con; sleep 10
    "$BASE/grabar.sh" "$OUT" "$v$i" registros presupuestos distribucion-periodo tendencias
    for t in presupuestos distribucion-periodo tendencias; do
      n="$OUT/$v$i-$t"
      [[ -e $n.trace ]] && python3 "$BASE/analizar.py" "$n.trace" "$n.marcas.json" "$n.json" \
        --dsym "$APPS/$v/Yala.app.dSYM/Contents/Resources/DWARF/Yala"
    done
  done
done
echo "Falta el vídeo de la primera entrada (Device MCP) y pasarlo por $BASE/parpadeos.py"
