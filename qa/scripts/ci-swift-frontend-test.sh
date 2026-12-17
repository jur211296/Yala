#!/usr/bin/env bash
# Banco de `ci-swift-frontend.sh` (2026-12-16). Corre en el job `coverage-index`, con un compilador de mentira.
#
#   bash qa/scripts/ci-swift-frontend-test.sh
#
# Lo que no puede fallar: que toque SOLO la emisión del módulo de `YalaTests`. Si vaciara las fuentes de
# una compilación de objetos, las pruebas desaparecerían del binario con el build en verde; si vaciara el
# módulo de `Yala`, no compilaría ninguna prueba.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SUT="$AQUI/ci-swift-frontend.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fallos=0
es() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FALLO $1: «$2» ≠ «$3»"; fallos=$((fallos+1)); fi; }

# El de mentira apunta un argumento por línea y sale con el código que se le pida.
mkdir -p "$T/usr/bin" "$T/usr/lib"; echo hola > "$T/usr/lib/dentro"
cat > "$T/usr/bin/swift-frontend" <<'R'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$SALIDA"
exit "${CODIGO:-0}"
R
chmod +x "$T/usr/bin/swift-frontend"; echo otro > "$T/usr/bin/swiftc"
export YALA_TOOLCHAIN_USR="$T/usr" SALIDA="$T/sal" TMPDIR="$T"
VACIO="$T/yala-modulo-de-pruebas-vacio.swift"
corre() { bash "$SUT" "$@"; }
igual() { # igual <desc> <args…>: llegan tal cual
  local d="$1"; shift; corre "$@"; printf '%s\n' "$@" > "$T/esp"
  if cmp -s "$T/esp" "$T/sal"; then echo "ok   $d"; else echo "FALLO $d"; fallos=$((fallos+1)); fi; }

igual "1 compilar objetos de YalaTests pasa intacto" -frontend -c -primary-file /r/YalaTests/A.swift /r/YalaTests/B.swift -module-name YalaTests -o /d/A.o
igual "2 compilar con -emit-module además de -c pasa intacto" -frontend -c /r/YalaTests/A.swift -emit-module -module-name YalaTests
igual "3 emitir el módulo de la app pasa intacto" -frontend -emit-module /r/Yala/A.swift -module-name Yala -o /d/Yala.swiftmodule
igual "4 emitir el de YalaUITests pasa intacto" -frontend -emit-module /r/YalaUITests/A.swift -module-name YalaUITests
igual "5 las consultas del driver pasan intactas" -frontend -print-target-info
igual "6 un argumento con espacios llega entero" -frontend -c "/r/con espacio/A.swift" -module-name Yala

corre -frontend -emit-module /r/YalaTests/A.swift "/r/YalaTests/con espacio/B.swift" -target x -module-name YalaTests -emit-module-path /d/m.swiftmodule -o /d/m.swiftmodule
es "7 emitir el de YalaTests: un solo .swift" "$(grep -c '\.swift$' "$T/sal")" "1"
es "8 y es el vacío" "$(grep '\.swift$' "$T/sal")" "$VACIO"
es "9 que existe y no tiene nada" "$(test -f "$VACIO" && ! test -s "$VACIO" && echo si)" "si"
es "10 las salidas se conservan" "$(grep -c '^/d/m.swiftmodule$' "$T/sal")" "2"
es "11 el resto de argumentos también" "$(grep -vc '\.swift$' "$T/sal")" "10"

printf '/r/YalaTests/A.swift\n/r/YalaTests/B.swift\n' > "$T/fuentes"
corre -frontend -emit-module -filelist "$T/fuentes" -module-name YalaTests -o /d/m.swiftmodule
es "12 con -filelist, la lista es otra" "$(grep -A1 '^-filelist$' "$T/sal" | tail -1)" "$VACIO.lista"
es "13 y solo nombra el vacío" "$(cat "$VACIO.lista")" "$VACIO"
es "14 sin tocar la lista original" "$(wc -l < "$T/fuentes" | tr -d ' ')" "2"

CODIGO=3 bash "$SUT" -frontend -emit-module /r/YalaTests/A.swift -module-name YalaTests; es "15 propaga el código al emitir" "$?" "3"
CODIGO=1 bash "$SUT" -frontend -c /r/YalaTests/A.swift -module-name YalaTests; es "16 propaga el código al compilar" "$?" "1"
TMPDIR="$T/no-existe" bash "$SUT" -frontend -emit-module /r/YalaTests/A.swift -module-name YalaTests 2>/dev/null
es "17 si no puede escribir el vacío, emite entero" "$(grep -c '^/r/YalaTests/A.swift$' "$T/sal")" "1"
# El espejo del toolchain: sin él, el build en frío cae (ver la cabecera del script).
E1=$(bash "$SUT" --espejo "$T/espejo")
es "20 el espejo imprime la ruta de su compilador" "$E1" "$T/espejo/usr/bin/swift-frontend"
es "21 lib resuelve al toolchain real" "$(cat "$T/espejo/usr/lib/dentro")" "hola"
es "22 el resto de bin también" "$(cat "$T/espejo/usr/bin/swiftc")" "otro"
"$E1" -frontend -emit-module /r/YalaTests/A.swift -module-name YalaTests
es "23 el compilador del espejo es el envoltorio" "$(grep '\.swift$' "$T/sal")" "$VACIO"
es "24 montarlo dos veces no falla" "$(bash "$SUT" --espejo "$T/espejo")" "$E1"
es "25 sin toolchain sale con 1" "$(YALA_TOOLCHAIN_USR="$T/nada" bash "$SUT" --espejo "$T/e2" 2>/dev/null; echo $?)" "1"
es "18 qa.yml lo usa en el build de los unit" "$(grep -c 'SWIFT_DRIVER_SWIFT_FRONTEND_EXEC=.*qa/scripts/ci-swift-frontend.sh --espejo' "$AQUI/../../.github/workflows/qa.yml")" "1"
es "19 es ejecutable" "$(test -x "$SUT" && echo si)" "si"

echo
if [ "$fallos" -eq 0 ]; then echo "ci-swift-frontend-test: todo ok"; exit 0; fi
echo "ci-swift-frontend-test: $fallos fallo(s)"; exit 1
