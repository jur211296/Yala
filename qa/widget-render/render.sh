#!/bin/bash
# Pinta todos los widgets con una foto del App Group y deja los PNG en <carpeta de salida>.
#
#   render.sh build <raíz del repo>                         compila el banco (sin simulador arrancado: -jobs 2)
#   render.sh run <foto.plist> <carpeta de salida> [slug]    lo instala y lo lanza en el simulador (arrancado)
#
# Variables: WIDGET_RENDER_UDID (por defecto, un iPhone 17 Pro disponible, el que se llame así si lo hay),
# WIDGET_RENDER_DERIVED (DerivedData; por defecto, `qa/widget-render/build/DerivedData`, en disco local),
# WIDGET_RENDER_CLOCK (segundos desde 1970; por defecto, la hora de la foto).
# La foto se saca con export-snapshot.sh. Ver README.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# Hasta el 14-dic-2026 los dos por defecto eran fijos: un UDID de iOS 27.0 que ya no existe y un DerivedData en
# /Volumes/ExtDev, donde xcodebuild se cuelga resolviendo paquetes. `build` fallaba sin pasos a mano.
# Por tipo de dispositivo y no solo por nombre: una sesión crea su propio iPhone 17 Pro con otro nombre.
UDID="${WIDGET_RENDER_UDID:-$(xcrun simctl list devices available -j | python3 -c '
import json, sys
tipo = "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro"
todos = [d for ds in json.load(sys.stdin)["devices"].values() for d in ds if d.get("deviceTypeIdentifier") == tipo]
todos.sort(key=lambda d: d["name"] != "iPhone 17 Pro")
print(todos[0]["udid"] if todos else "")
')}"
[ -n "$UDID" ] || { echo "render: no hay ningún simulador iPhone 17 Pro disponible; pasa WIDGET_RENDER_UDID"; exit 2; }
DERIVED="${WIDGET_RENDER_DERIVED:-$HERE/build/DerivedData}"
BUNDLE="com.jurgenschmidt.widgetrender"

case "${1:-}" in
  build)
    ROOT="${2:?raíz del repo}"
    "$HERE/prepare-sources.sh" "$ROOT"
    ( cd "$HERE" && xcodegen generate --quiet )
    xcodebuild -project "$HERE/WidgetRender.xcodeproj" -scheme WidgetRender \
      -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$DERIVED" -jobs 2 build -quiet
    echo "render: compilado en $DERIVED"
    ;;
  run)
    SNAP="${2:?foto.plist}"; OUT="${3:?carpeta de salida}"; ONLY="${4:-}"
    APP="$DERIVED/Build/Products/Debug-iphonesimulator/WidgetRender.app"
    [ -d "$APP" ] || { echo "render: falta compilar ($APP)"; exit 1; }
    mkdir -p "$OUT"
    xcrun simctl install "$UDID" "$APP"
    ARGS=(-snapshot "$SNAP" -AppleLanguages "(es-419)" -AppleLocale es_PE)
    [ -n "${WIDGET_RENDER_CLOCK:-}" ] && ARGS+=(-clock "$WIDGET_RENDER_CLOCK")
    [ -n "$ONLY" ] && ARGS+=(-only "$ONLY")
    DATA="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)"
    rm -f "$DATA/Documents/out/done.txt"
    xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE" "${ARGS[@]}" >/dev/null
    for _ in $(seq 1 240); do
      [ -f "$DATA/Documents/out/done.txt" ] && break
      sleep 1
    done
    [ -f "$DATA/Documents/out/done.txt" ] || { echo "render: no terminó en 4 min"; exit 1; }
    cp "$DATA/Documents/out/"*.png "$OUT/"
    cat "$DATA/Documents/out/done.txt"; echo
    xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    ;;
  *)
    sed -n '2,10p' "$0"; exit 2 ;;
esac
