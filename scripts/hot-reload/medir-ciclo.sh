#!/bin/bash
# Mide el ciclo normal SIN recarga: compilar (incremental) + instalar + relanzar +
# volver a la pantalla, hasta que su elemento aparece en el árbol de accesibilidad.
# Uso: medir-ciclo.sh <fichero> <línea> <pantalla: panel|hoja-fx|salud> [args app…]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(git -C "$HERE" rev-parse --show-toplevel)"
file="$1"; line="$2"; screen="$3"; shift 3
UDID="${HR_SIM:-$(xcrun simctl list devices booted | grep -m1 'iPhone 17 Pro' | grep -oE '[0-9A-F-]{36}')}"
DD="$HOME/Library/Caches/yala-hotreload/$(basename "$ROOT")/dd"
APP="$DD/Build/Products/Debug-Dev-iphonesimulator/Yala.app"
BUNDLE=com.jurgenschmidt.yala.dev

ui_has() { local out; out=$(axe describe-ui --udid "$UDID" 2>/dev/null || true); [[ "$out" == *"$1"* ]]; }
wait_label() { for _ in $(seq 1 120); do ui_has "$1" && return 0; sleep 0.25; done; return 1; }
tap() { axe tap -x "$1" -y "$2" --udid "$UDID" >/dev/null 2>&1; }

# Un cambio visual mínimo: alterna "+ 0" al final del primer spacing de la línea.
if grep -q 'Spacing\.[a-z]* + 0' <(sed -n "${line}p" "$ROOT/$file"); then
  sed -i '' -E "${line}s/(Spacing\.[a-z]+) \+ 0/\1/" "$ROOT/$file"
else
  sed -i '' -E "${line}s/(Spacing\.[a-z]+)/\1 + 0/" "$ROOT/$file"
fi
t0=$(python3 -c 'import time;print(time.time())')
"$HERE/hr.sh" build >/dev/null
t1=$(python3 -c 'import time;print(time.time())')
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE" "$@" >/dev/null
wait_label "Pérdida por tipo de cambio"
# Las hojas no salen en el árbol de axe: se detectan por imagen. Se toca y se
# compara la captura con la del Panel hasta que cambia de verdad; si el toque
# se pierde (la app tarda en aceptar toques tras arrancar), se repite.
open_sheet() {
  local x="$1" y="$2" tmp; tmp=$(mktemp -d)
  sleep 0.5; xcrun simctl io "$UDID" screenshot "$tmp/a.png" >/dev/null 2>&1
  for i in $(seq 1 40); do
    if [ $((i % 6)) -eq 1 ]; then tap "$x" "$y"; fi
    xcrun simctl io "$UDID" screenshot "$tmp/b.png" >/dev/null 2>&1
    local d; d=$( { magick compare -metric RMSE "$tmp/a.png" "$tmp/b.png" null: 2>&1 || true; } | sed -E 's/.*\(([0-9.]+)\).*/\1/')
    if python3 -c "import sys; sys.exit(0 if float('$d' or 0) > 0.12 else 1)"; then rm -rf "$tmp"; return 0; fi
    sleep 0.25
  done
  rm -rf "$tmp"; return 1
}
case "$screen" in
  hoja-fx) open_sheet 200 330 ;;
  salud) open_sheet 200 545 ;;
esac
t2=$(python3 -c 'import time;print(time.time())')
python3 -c "print(f'ciclo $screen: compilar {$t1-$t0:.1f} s · instalar+relanzar+navegar {$t2-$t1:.1f} s · total {$t2-$t0:.1f} s')"
