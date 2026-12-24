#!/usr/bin/env bash
# Banco de `ci-unit-paralelo.sh`, que corre las tandas de los unit a la vez en un Mac. Si se rompe hacia el
# verde, un PR mergea con una tanda en rojo o sin correr. Todo falso: ni simulador ni `xcodebuild`.
#
#   bash qa/scripts/ci-unit-paralelo-test.sh
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$AQUI/ci-unit-paralelo.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fallos=0
ok()  { echo "  ok  $1"; }
mal() { echo "  MAL $1"; fallos=$((fallos + 1)); }
es()  { if [ "$2" = "$3" ]; then ok "$1"; else mal "$1 — «${2}», esperado «${3}»"; fi; }

# Simulador: el UDID sale del nombre pedido, así se ve si dos tandas comparten uno.
cat > "$T/fondo" <<'F'
#!/usr/bin/env bash
case "$1" in
  lanzar) mkdir -p "$SIM_FONDO_DIR"; echo "udid=U-${SIM_NAME// /_}" > "$SIM_FONDO_DIR/salidas"; echo "resumen ${SIM_NAME}" > "$SIM_FONDO_DIR/resumen" ;;
  esperar) [ "${SIN_SIM:-}" != "$SIM_NAME" ] ;;
  udid) sed -n 's/^udid=//p' "$SIM_FONDO_DIR/salidas" | tail -1 | grep . ;;
esac
F
cat > "$T/tandas" <<'F'
#!/usr/bin/env bash
[ "${VACIA:-}" = "$1" ] || echo "-only-testing:YalaTests/T$1"
F
# Una tanda: anota lo que recibe y a qué hora empieza y acaba; el código sale de RC_<k>.
cat > "$T/reintentar" <<'F'
#!/usr/bin/env bash
k=$(printf '%s\n' "$@" | sed -n 's|.*YalaTests/T||p')
printf '%s\n' "$@" > "$REG/args-$k"
date +%s > "$REG/ini-$k"; sleep 2; date +%s > "$REG/fin-$k"
echo "✔ Test x$k() passed after 0.001 seconds."
v="ROJOS_$k"; [ -z "${!v:-}" ] || echo "rojos=${!v}" >> "$GITHUB_OUTPUT"
[ "${MUERE:-}" != "$k" ] || kill -9 "$PPID"
v="RC_$k"; exit "${!v:-0}"
F
printf '#!/usr/bin/env bash\necho "$*" >> "$REG/xcrun"\n' > "$T/xcrun"
chmod +x "$T/xcrun"

correr() { # correr <etiqueta> VAR=…; deja $T/log, $T/out y rc
  rm -rf "$T/d" "$T/reg" "$T/dd"; mkdir -p "$T/reg" "$T/dd/Build/Products"; echo hola > "$T/dd/Build/Products/f"; : > "$T/out"
  local e=(env -i PATH="$PATH" HOME="$HOME" REG="$T/reg" PARALELO_DIR="$T/d" DERIVED="$T/dd" CI_FONDO="$T/fondo"
    CI_TANDAS="$T/tandas" CI_REINTENTAR="$T/reintentar" XCRUN="$T/xcrun" PARALELO_LATIDO=1 GITHUB_OUTPUT="$T/out" "$@")
  "${e[@]}" bash "$SCRIPT" lanzar 3 > "$T/log" 2>&1 && "${e[@]}" bash "$SCRIPT" esperar >> "$T/log" 2>&1 \
    && "${e[@]}" bash "$SCRIPT" arrancar 3 >> "$T/log" 2>&1 \
    && "${e[@]}" bash "$SCRIPT" correr 3 --cuarentena "$T/c.json" -- test-without-building -scheme "Yala Dev" >> "$T/log" 2>&1
  rc=$?
}

echo "todo en verde"
correr A=1
es "sale 0" "$rc" 0
es "un simulador distinto por tanda" "$(cat "$T"/reg/args-* | grep -o 'id=U-.*' | sort -u | wc -l | tr -d ' ')" 3
es "una copia del build por tanda" "$(cat "$T"/reg/args-* | grep -c "^$T/d/dd-[123]$")" 3
es "la copia trae los productos" "$(cat "$T/d/dd-3/Build/Products/f")" hola
es "corren a la vez" "$([ "$(cat "$T"/reg/ini-* | sort -n | tail -1)" -lt "$(cat "$T"/reg/fin-* | sort -n | head -1)" ] && echo si)" si
es "los argumentos con espacios llegan enteros" "$(grep -c '^Yala Dev$' "$T/reg/args-2")" 1
es "vigila la primera prueba" "$(grep -A1 -- '--primera-prueba' "$T/reg/args-1" | tail -1)" 600
es "pasa la cuarentena" "$(grep -c "^$T/c.json$" "$T/reg/args-3")" 1
es "arranca los tres" "$(grep -c '^simctl boot U-' "$T/reg/xcrun")" 3
es "deja el udid del primero" "$(sed -n 's/^udid=//p' "$T/out")" "U-iPhone_17_Pro"
es "el log de cada tanda sale" "$(grep -c '^✔ Test x' "$T/log")" 3

echo "lo que tiene que dar rojo"
correr RC_2=1 ROJOS_2='YalaTests/A/b()' RC_3=65 ROJOS_3='YalaTests/C/d()'
es "una tanda en rojo → 1" "$rc" 1
es "los rojos de todas" "$(sed -n 's/^rojos=//p' "$T/out")" 'YalaTests/A/b(); YalaTests/C/d()'
es "las otras acaban igual" "$(find "$T/reg" -name 'fin-*' | wc -l | tr -d ' ')" 3
correr VACIA=3
es "selección vacía → rojo" "$rc" 1
es "y sin llamar a xcodebuild para ella" "$([ -f "$T/reg/args-3" ] || echo no)" no
correr MUERE=2
es "una tanda que muere sin código → rojo" "$rc" 1
grep -q "La tanda 2 murió sin dejar resultado" "$T/log" && ok "y lo dice" || mal "no dice que murió: $(tail -5 "$T/log")"
correr SIN_SIM="iPhone 17 Pro - tanda 2"
es "una tanda sin simulador → rojo antes de probar" "$rc/$(find "$T/reg" -name 'args-*' | wc -l | tr -d ' ')" "1/0"
rm -rf "$T/d"
env PARALELO_DIR="$T/d" bash "$SCRIPT" esperar > /dev/null 2>&1; es "esperar sin lanzar → 1" "$?" 1
env PARALELO_DIR="$T/d" bash "$SCRIPT" correr 0 -- x > /dev/null 2>&1; es "cero tandas → 2" "$?" 2

echo
if [ "$fallos" -eq 0 ]; then echo "ci-unit-paralelo: todo en orden"; else echo "ci-unit-paralelo: $fallos caso(s) MAL"; exit 1; fi
