#!/usr/bin/env bash
# Banco de dos pasos de `qa.yml` que viven dentro del YAML: «Resultado de la tanda» (job `ui`) y «¿Hay algo que
# avisar?» (job `aviso`). Saca el `run:` de cada uno y lo corre con salidas de mentira. No llama a GitHub.
#
#   bash qa/scripts/ci-aviso-test.sh
#
# POR QUÉ (2026-12-24, YAL-743 y YAL-744). De estos dos pasos depende que una tanda cortada no se lea como verde y que
# el aviso calle SOLO cuando el rojo es de trabajos sin máquina. Quién decide si quedan intentos es
# `relanzar-no-adquiridos.py --desde-aviso`, con su propio banco.
set -uo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
YML="$AQUI/../../.github/workflows/qa.yml"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }
tiene() { case "$2" in *"$3"*) echo "  ✓ $1" ;; *) echo "  ✗ $1 — falta «$3»"; fallos=$((fallos + 1)) ;; esac; }

saca() { # saca NOMBRE-DEL-PASO FICHERO: el cuerpo de su `run: |`, sin sangría
  python3 -I - "$YML" "$1" > "$2" <<'PY'
import sys, textwrap
lineas = open(sys.argv[1], encoding="utf-8").read().split("\n")
i = lineas.index(f"      - name: {sys.argv[2]}")
i = next(k for k in range(i, len(lineas)) if lineas[k] == "        run: |") + 1
j = next((k for k in range(i, len(lineas)) if lineas[k].strip() and not lineas[k].startswith(" " * 10)), len(lineas))
print(textwrap.dedent("\n".join(lineas[i:j])))
PY
}
saca "¿Hay algo que avisar?" "$T/aviso.sh"
saca "Resultado de la tanda" "$T/resultado.sh"
sed -i.bak 's/\${{ matrix.tanda }}/7/g' "$T/resultado.sh"
N="$(sed -nE 's/^UI_TANDAS="([0-9 ]+)"$/\1/p' "$T/aviso.sh" | wc -w | tr -d ' ')"
[ "$N" -gt 0 ] && [ -s "$T/resultado.sh" ] || { echo "❌ ci-aviso-test: no encuentro los pasos en qa.yml"; exit 1; }

echo "── resultado de la tanda"
# resultado DESCRIPCIÓN PASO CONTEO VEREDICTO ESPERADO
resultado() {
  : > "$T/out"
  RESULTADO="$2" CONTEO="$3" VEREDICTO="$4" DETALLE="" GITHUB_OUTPUT="$T/out" bash -e "$T/resultado.sh"
  caso "$1" "$(sed -n 's/^ui_7=//p' "$T/out")" "$5"
}
resultado "todo verde" success con_tests "" success
resultado "rojo de verdad" failure con_tests failure failure
resultado "rojo en cuarentena" failure con_tests success success
resultado "agotó el tope sin un caso" failure sin_tests sin_tests sin_tests
resultado "agotó el tope sin un caso y el conteo no contestó" failure "" sin_tests sin_tests
resultado "cortada a medias" failure cortada cortada cortada
resultado "cortada y el veredicto no contestó" failure cortada "" cortada
resultado "el paquete no cargó" failure no_cargo failure sin_tests

echo "── aviso"
# aviso ESCENARIO [VAR=valor …]: por defecto, un PR con todo en verde. UI=x pone las N tandas a x.
aviso() {
  local d="$T/$1" k; shift
  mkdir -p "$d"; : > "$d/out"
  (
    export R_UNIT_PURE=success R_UNIT_PURE_ROJOS="" R_UNIT_CONTEXT=success R_UNIT_CONTEXT_ROJOS="" UI_TOCABA=false UI=""
    export RESULTADO_JOB=success RESULTADO_UI=skipped REPO=o/r RAMA=x SHA=abc RUN_URL=http://run
    for v in "$@"; do case "$v" in UI=*|UI_TOCABA=*) export "${v?}" ;; esac; done
    for k in $(seq 1 "$N"); do export "R_UI_$k=$UI" "R_UIQ_$k="; done
    for v in "$@"; do export "${v?}"; done
    GITHUB_OUTPUT="$d/out" GITHUB_STEP_SUMMARY="$d/resumen" bash "$T/aviso.sh" > "$d/salida" 2>&1
  ) || { echo "  ✗ el paso murió en $(basename "$d")"; cat "$d/salida"; fallos=$((fallos + 1)); }
}
val() { sed -n "s/^$2=//p" "$T/$1/out"; }

aviso verde
caso "PR en verde: no avisa" "$(val verde hay_aviso)" no
aviso sinmaq R_UNIT_PURE= R_UNIT_CONTEXT= RESULTADO_JOB=failure
caso "PR sin máquina: puede esperar" "$(val sinmaq hay_aviso) $(val sinmaq puede_esperar)" "si si"
caso "  y dice que no corrió" "$(val sinmaq asunto)" "la suite NO llego a correr"
aviso rojo R_UNIT_PURE=failure R_UNIT_PURE_ROJOS=FooTests RESULTADO_JOB=failure
caso "fallo de verdad: avisa ya" "$(val rojo hay_aviso) $(val rojo puede_esperar)" "si no"
aviso rojoymaq R_UNIT_PURE=failure R_UNIT_CONTEXT= RESULTADO_JOB=failure
caso "fallo de verdad y otra pieza sin correr: avisa ya" "$(val rojoymaq puede_esperar)" no
tiene "  y nombra el fallo" "$(cat "$T/rojoymaq/out")" "Unit tests (pure-logic)"

aviso nverde UI_TOCABA=true UI=success
caso "nocturna en verde: no avisa" "$(val nverde hay_aviso)" no
aviso nmaq UI_TOCABA=true UI=success "R_UI_$N="
caso "nocturna con la última tanda sin máquina: puede esperar" "$(val nmaq hay_aviso) $(val nmaq puede_esperar)" "si si"
aviso nmaqrojo UI_TOCABA=true UI=success R_UI_2= R_UI_3=failure
caso "nocturna sin una máquina y con un rojo: avisa ya" "$(val nmaqrojo puede_esperar)" no
tiene "  y nombra la tanda en rojo" "$(cat "$T/nmaqrojo/out")" "UI tests (YalaUITests, tanda 3)"
aviso ncorta UI_TOCABA=true UI=success R_UI_4=cortada "R_UIQ_4=no llegó al final: terminó 81 casos"
caso "nocturna con una tanda cortada: nunca verde" "$(val ncorta hay_aviso) $(val ncorta puede_esperar)" "si no"
tiene "  y dice hasta dónde llegó" "$(cat "$T/ncorta/out")" "tanda 4), CORTADA: no llegó al final: terminó 81 casos"
aviso ncero UI_TOCABA=true UI=success R_UI_5=sin_tests "R_UIQ_5=no llegó al final y no terminó ningún caso"
caso "nocturna con una tanda que no probó nada: nunca verde" "$(val ncero hay_aviso) $(val ncero asunto)" "si la UI no ejecuto ningun test"

echo "── el cableado en qa.yml"
caso "el aviso pregunta al que relanza" "$(grep -c 'relanzar-no-adquiridos.py .*--desde-aviso' "$YML")" 1
caso "solo si puede esperar" "$(grep -c "if: \${{ steps.componer.outputs.puede_esperar == 'si' }}" "$YML")" 1
caso "y calla solo si se relanza" "$(grep -c "hay_aviso == 'si' && steps.relanzar.outputs.se_relanza != 'si'" "$YML")" 1

if [ "$fallos" = 0 ]; then echo "✅ ci-aviso-test: todo en verde"; else echo "❌ ci-aviso-test: $fallos caso(s) en rojo"; exit 1; fi
