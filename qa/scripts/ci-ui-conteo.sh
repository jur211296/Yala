#!/usr/bin/env bash
# ¿Ejecutó tests de verdad esta tanda de UI? Lo llama el paso «¿Ejecutó tests la tanda?» del job
# `ui` de `.github/workflows/qa.yml`, justo después de `xcodebuild test-without-building`.
#
#   bash qa/scripts/ci-ui-conteo.sh <ruta.xcresult> <log de xcodebuild>
#
# POR QUÉ EXISTE (2026-11-07). Del 5 al 7-nov las nueve tandas de la nocturna corrieron CERO tests:
# el paquete `YalaUITests` no cargaba en el simulador («Failed to load the test bundle», runtime iOS
# 27.2 con Xcode 27.1; ver la cabecera de `ci-simulador.sh`). El paso de UI es advisory
# (`continue-on-error`), así que salía `failure` pintado de verde, y el aviso decía «hay tests de UI
# en rojo»: lo mismo que una noche con un rojo de verdad. Nadie distinguía «un test falló» de «no se
# probó nada». Este paso lee el `.xcresult` y el log y dice cuál de las dos fue.
#
# Qué contesta (`estado=` en $GITHUB_OUTPUT, más `ejecutados`, `pasados`, `fallados`, `omitidos`,
# `runtime`):
#   con_tests     corrió al menos un test (pasara o fallara). Los rojos siguen siendo advisory.
#   no_cargo      el paquete no cargó y no corrió ninguno. Sale con 1: la tanda se pone en rojo.
#   sin_tests     el `.xcresult` se lee y no corrió ninguno, sin error de carga a la vista. Sale con 1.
#   solo_omitidos todos los casos se saltaron (`XCTSkip`). Aviso, sale con 0: no es un fallo de entorno.
#   cortada       el paso murió a medias (casi siempre, su tope de 110 min): no dejó `.xcresult` y el
#                 log no llega al final de `xcodebuild`, pero terminó algún caso. Sale con 1.
#   ilegible      `xcodebuild` acabó y corrió casos, pero su `.xcresult` no se lee. Aviso, sale con 0.
#
# Sale con 1 en `no_cargo`, `sin_tests` y `cortada`. Es la única forma en que la UI pone su job en
# rojo: un test en rojo sigue sin hacerlo (la UI sigue advisory); una tanda que no probó nada, o que
# se quedó a medias, sí, porque un verde ahí miente.
#
# SIN `.xcresult` MANDA EL LOG (2026-12-24, YAL-744). Una tanda que agota su tope nunca deja un
# `.xcresult` legible (29 de 29 en las nocturnas del 11 al 24-dic). Hasta ese día eso era `ilegible` y
# el job salía en verde: la tanda 10 del 24-dic gastó 110 min, no terminó ni un caso y salió verde.
#
# Variables: TANDA (para los textos) · XCRUN (el banco pone uno falso) · GITHUB_OUTPUT ·
# GITHUB_STEP_SUMMARY.
# Banco: qa/scripts/ci-ui-conteo-test.sh
set -uo pipefail

RB="${1:?falta la ruta del .xcresult}"
LOG="${2:?falta el log de xcodebuild}"
TANDA="${TANDA:-?}"
XCRUN="${XCRUN:-xcrun}"

# Los comandos de flujo de GitHub cortan en `%`, CR y LF.
anota() { local s="${2//'%'/%25}"; s="${s//$'\r'/%0D}"; s="${s//$'\n'/%0A}"; echo "::$1 title=$3::$s"; }
sal() { [ -z "${GITHUB_OUTPUT:-}" ] || echo "$1=$2" >> "$GITHUB_OUTPUT"; echo "  → $1=$2"; }

json=""
if [ -d "$RB" ]; then
  json="$("$XCRUN" xcresulttool get test-results summary --path "$RB" --compact 2>/dev/null)" || json=""
fi

# Una línea: pasados fallados esperados omitidos total carga runtime  ·  o nada si no se lee.
cifras="$(printf '%s' "$json" | python3 -I -c '
import json, sys
try:
    d = json.loads(sys.stdin.read())
except ValueError:
    sys.exit()
if not isinstance(d, dict) or "totalTestCount" not in d:
    sys.exit()
n = lambda k: int(d.get(k) or 0)
rt = "?"
for dc in d.get("devicesAndConfigurations") or []:
    dev = dc.get("device") or {}
    if dev.get("osVersion"):
        rt = "iOS %s (%s)" % (dev["osVersion"], dev.get("osBuildNumber") or "?")
        break
carga = any("Failed to load the test bundle" in (f.get("failureText") or "")
            for f in d.get("testFailures") or [])
print(n("passedTests"), n("failedTests"), n("expectedFailures"), n("skippedTests"),
      n("totalTestCount"), "si" if carga else "no", rt.replace(" ", "_"))
')"

no_cargo_log=no
grep -q "Failed to load the test bundle" "$LOG" 2>/dev/null && no_cargo_log=si
# La causa que da dyld (`Symbol not found…`, `Library not loaded…`), si la hay: la primera basta.
causa="$(grep -m1 -oE "(Symbol not found|Library not loaded)[^)]{0,200}" "$LOG" 2>/dev/null || true)"

total=0
if [ -z "$cifras" ]; then
  # Casos terminados según el log. Cuenta ejecuciones: un caso repetido por `-retry` suma dos.
  cuenta() { local n; n="$(grep -cE "Test Case '-\[[^]]+\]' $1 \(" "$LOG" 2>/dev/null)"; echo "${n:-0}"; }
  pasados="$(cuenta passed)"; fallados="$(cuenta failed)"; omitidos="$(cuenta skipped)"; runtime="?"
  ejecutados=$((pasados + fallados)); total=$((ejecutados + omitidos))
  if [ "$no_cargo_log" = si ]; then estado=no_cargo; ejecutados=0; pasados=0; fallados=0; omitidos=0
  elif [ "$total" -eq 0 ]; then estado=sin_tests
  elif ! grep -qE '\*\* TEST EXECUTE (SUCCEEDED|FAILED) \*\*' "$LOG"; then
    [ "$ejecutados" -gt 0 ] && estado=cortada || estado=sin_tests
  else estado=ilegible
  fi
else
  read -r pasados fallados esperados omitidos total carga_rb runtime <<< "$cifras"
  runtime="${runtime//_/ }"
  ejecutados=$((pasados + fallados + esperados))
  # El runner que muere al arrancar deja en el `.xcresult` un «caso» rojo que es el texto del error («YalaUITests-Runner
  # encountered an error»): 1 ejecutado, 0 de verdad. Tres tandas salieron verdes así (dos el 16-dic y una el 24-dic).
  # Sin ningún caso verde y sin ningún caso terminado en el log, no corrió nada.
  if [ "$pasados" -eq 0 ] && [ -s "$LOG" ] && ! grep -qE "Test Case '-\[[^]]+\]' (passed|failed|skipped) \(" "$LOG"; then
    ejecutados=0; fallados=0
  fi
  if [ "$ejecutados" -gt 0 ]; then estado=con_tests
  elif [ "$no_cargo_log" = si ] || [ "$carga_rb" = si ]; then estado=no_cargo
  elif [ "$total" -gt 0 ] && [ "$omitidos" -eq "$total" ]; then estado=solo_omitidos
  else estado=sin_tests
  fi
fi

sal estado "$estado"
sal ejecutados "$ejecutados"
sal pasados "$pasados"
sal fallados "$fallados"
sal omitidos "$omitidos"
sal runtime "$runtime"
linea="Tanda $TANDA: $ejecutados tests ejecutados ($pasados pasaron, $fallados fallaron, $omitidos omitidos) en $runtime."
[ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "**$linea** Estado: \`$estado\`." >> "$GITHUB_STEP_SUMMARY"

case "$estado" in
  con_tests)
    anota notice "$linea" "Tanda $TANDA" ;;
  solo_omitidos)
    anota warning "$linea Todos los casos se saltaron: no es un fallo de entorno, pero esta tanda no probó nada." "Tanda $TANDA solo omitidos" ;;
  no_cargo)
    anota error "Tanda $TANDA: el paquete YalaUITests NO CARGÓ y no se ejecutó ningún test (runtime $runtime). No es un rojo de test ni un verde: es el entorno. ${causa:+Causa de dyld: $causa. }Si el runtime es más nuevo que el SDK del Xcode, mira qa/scripts/ci-simulador.sh." "Tanda $TANDA sin tests: el paquete no cargó"
    exit 1 ;;
  sin_tests)
    anota error "Tanda $TANDA: no se registra ningún test ejecutado (total $total, runtime $runtime). La selección quedó vacía, el runner murió antes del primero o el paso agotó su tope sin terminar ninguno: esta tanda no probó nada." "Tanda $TANDA sin tests"
    exit 1 ;;
  cortada)
    anota error "Tanda $TANDA CORTADA a medias: terminó $ejecutados casos y no llegó al final (casi siempre, el tope de 110 min). Las suites que no abrió no han corrido esta noche. Si se repite, regenera qa/ci-ui-tiempos.json o añade tandas." "Tanda $TANDA cortada"
    exit 1 ;;
  ilegible)
    anota warning "Tanda $TANDA: xcodebuild acabó, pero no hay un .xcresult legible en $RB. Según el log, $ejecutados casos ejecutados; manda el resultado del paso de tests." "Tanda $TANDA sin conteo" ;;
esac
exit 0
