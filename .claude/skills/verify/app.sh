#!/bin/bash
# app.sh — abre Yala Dev en el simulador con datos sembrados y comprueba que una pantalla enseña lo que debe.
#
#   bash .claude/skills/verify/app.sh --espera "texto" [--espera "otro"] [--pantalla panel] [--captura f.png] [-- <args de la app>]
#
# --espera    texto que tiene que verse (se busca en el árbol de accesibilidad). Se puede repetir. Obligatorio: sin él
#             la corrida solo diría que la app no se cierra.
# --pantalla  panel (por defecto) · statistics · records · categories · planning · budgets · groups · inbox ·
#             scheduledPayments. Es `-uitest-deeplink`; lista en `AppBootstrapper.uitestDeeplinkDestination`.
# -- args     más ganchos `-uitest-…` (docblocks de `Yala/App/UITestHooks.swift`). Van detrás de los de base.
#
# Compila solo la app, no las pruebas, y reusa la compilación de `pruebas-rapidas.sh` si vale para el árbol de ahora. Va
# en su propio DerivedData: compilar en el de `pruebas-rapidas.sh` dejaría allí una app que su huella no conoce.
# Hace cola con `sim-lock.sh` y apaga el simulador al salir. Nunca borra el simulador ni toca un iPhone.
# Exit: 0 = se ve todo · 1 = algo falló (la línea ✗ dice qué) · 2 = uso.
set -u
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
BUNDLE="com.jurgenschmidt.yala.dev"

uso() { sed -n '4p' "$0" | sed 's/^# *//' >&2; exit 2; }
PANTALLA="panel"; CAPTURA=""; ESPERAS=(); EXTRA=(); TODO=("$@")
while [ $# -gt 0 ]; do
  case "$1" in
    --espera) [ $# -ge 2 ] || uso; ESPERAS+=("$2"); shift 2 ;;
    --pantalla) [ $# -ge 2 ] || uso; PANTALLA="$2"; shift 2 ;;
    --captura) [ $# -ge 2 ] || uso; CAPTURA="$2"; shift 2 ;;
    --) shift; EXTRA=("$@"); break ;;
    *) uso ;;
  esac
done
[ "${#ESPERAS[@]}" -gt 0 ] || uso

UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
for devs in json.load(sys.stdin)["devices"].values():
    for d in devs:
        if d["name"] == "iPhone 17 Pro":
            print(d["udid"]); sys.exit(0)')"
[ -n "$UDID" ] || { echo "✗ no hay un iPhone 17 Pro en el simulador"; exit 1; }

if [ -z "${YALA_VERIFY_EN_TURNO:-}" ]; then
  if bash "$RAIZ/qa/scripts/pruebas-rapidas.sh" estado 2>/dev/null | grep -q '^✓'; then
    DD="$RAIZ/.deriveddata/pruebas-rapidas"
  else
    DD="$RAIZ/.deriveddata/verify"
    mkdir -p "$DD"
    xcodebuild build -project "$RAIZ/Yala.xcodeproj" -scheme "Yala Dev" -derivedDataPath "$DD" \
      -destination "platform=iOS Simulator,id=$UDID" > "$DD/verify.log" 2>&1 \
      || { echo "✗ no compila (log: $DD/verify.log)"; grep -E "error:" "$DD/verify.log" | sort -u | head -10; exit 1; }
  fi
  export APP="$DD/Build/Products/Debug-Dev-iphonesimulator/Yala.app"
  echo "✓ compila"
  export YALA_VERIFY_EN_TURNO=1
  exec bash "$RAIZ/qa/scripts/sim-lock.sh" -- bash "$0" "${TODO[@]}"
fi

TMP="$(mktemp -d -t yala-verify)"
trap 'xcrun simctl shutdown "$UDID" >/dev/null 2>&1' EXIT
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || { echo "✗ el simulador no arranca (bash qa/scripts/disk-report.sh)"; exit 1; }
xcrun simctl install "$UDID" "$APP" || { echo "✗ no se instala"; exit 1; }
PID="$(xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE" \
  -uitest -uitest-reset -uitest-skip-onboarding -uitest-seed minimal -uitest-deeplink "$PANTALLA" \
  -AppleLanguages '(es)' -AppleLocale es_PE ${EXTRA[@]+"${EXTRA[@]}"} | awk '{print $NF}')"
[ -n "$PID" ] || { echo "✗ no se abre"; exit 1; }

FALTAN=("${ESPERAS[@]}")   # si el árbol nunca se deja leer, falta todo: nunca verde
for _ in $(seq 1 30); do
  sleep 1
  kill -0 "$PID" 2>/dev/null || { echo "✗ la app se cerró sola: ~/Library/Logs/DiagnosticReports"; exit 1; }
  axe describe-ui --udid "$UDID" > "$TMP/arbol.json" 2>/dev/null || continue
  FALTAN=()
  for t in "${ESPERAS[@]}"; do
    python3 -c '
import json, sys
def textos(n):
    if isinstance(n, dict):
        for k, v in n.items():
            if k in ("AXLabel", "AXValue", "title") and isinstance(v, str): yield v
            else: yield from textos(v)
    elif isinstance(n, list):
        for v in n: yield from textos(v)
limpia = lambda s: " ".join(s.split())
busco = limpia(sys.argv[2])
sys.exit(0 if any(busco in limpia(t) for t in textos(json.load(open(sys.argv[1])))) else 1)' "$TMP/arbol.json" "$t" 2>/dev/null || FALTAN+=("$t")
  done
  [ "${#FALTAN[@]}" -gt 0 ] || break
done
CAPTURA="${CAPTURA:-$TMP/pantalla.png}"
mkdir -p "$(dirname "$CAPTURA")"
xcrun simctl io "$UDID" screenshot "$CAPTURA" >/dev/null 2>&1
echo "Captura: $CAPTURA · árbol: $TMP/arbol.json"
if [ "${#FALTAN[@]}" -gt 0 ]; then
  for t in "${FALTAN[@]}"; do echo "✗ en $PANTALLA no se ve «${t}»"; done
  exit 1
fi
echo "✓ app en verde: $PANTALLA enseña lo que se esperaba"
