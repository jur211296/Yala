#!/usr/bin/env bash
# Banco de la promesa «un unit test en rojo pone `tests` en rojo» (2026-10-10). No compila ni toca
# ningún simulador: lee `.github/workflows/qa.yml` y unas copias mutadas en un directorio temporal.
#
#   bash qa/scripts/ci-unit-bloqueante-test.sh
#
# POR QUÉ EXISTE. `tests` es check requerido del ruleset de `2.1`, y el auto-merge (ADR-054 de
# casa) mergea en cuanto sale verde. Hasta el 2026-10-10 los pasos de unit llevaban
# `continue-on-error: true`: GitHub los pinta de verde aunque `xcodebuild` salga con 65, así que un
# PR en cola entraba con un unit en rojo. Volver a ponerlo no da ningún error —el CI sigue verde—,
# y por eso lo vigila este banco. Ticket: `ci-warns-but-does-not-block`.
#
# DESDE EL 2026-12-24 (YAL-738) el job `unit` y `unit-ayudante`, con los mismos pasos, compilan y se
# reparten pure-logic en dos mitades; si solo llega un Mac, lo corre todo. Del 2026-11-21 a ese día eran `build` y una matriz de tandas. El check `tests` es un
# job aparte que junta sus resultados (`ci-unit-resultado.sh`). Las reglas 1-4 miran los pasos del
# job `unit`; la 5, que `tests` siga siendo el veredicto de verdad.
#
# Lo que comprueba:
#   1. Ningún paso que corra tests (`test-without-building` o el script de reintentos) lleva
#      `continue-on-error`, en ninguna de sus formas (`true`, una expresión `${{ }}`…). Solo
#      `false` explícito pasa.
#   2. Los pasos de unit existen (`id: unit_pure`, `unit_pure_2` y `unit_context`, y la vuelta del ayudante, `_b`), corren tests, y en el job
#      hay al menos cinco pasos de test: un renombrado no puede dejar el banco mirando un job vacío.
#   3. `unit_context` corre aunque `unit_pure` salga en rojo (`if:` con `!cancelled()`). Sin eso, un
#      rojo de pure-logic lo saltaría y el job `aviso` leería ese `skipped` como «la suite no llegó
#      a correr»: el mismo rojo contado como otro.
#   4. Ningún paso de test repite la suite entera con `-retry-tests-on-failure`. Con Swift Testing
#      ese flag repite TODA la selección hasta 3 veces (ver `ci-reintentar-rojos.sh`), y un rojo
#      triplicado se come el tope del job.
#   5. El job `tests` existe, espera a `unit`, corre `ci-unit-resultado.sh` sin `continue-on-error`, y juzga lo
#      que `ci-unit-relevo.py veredicto` leyó de los dos Mac, sin atajos. `unit_pure` corre el reparto `1 2`, `unit_pure_2` el `2 2` y
#      `unit_context` el resto: con otro reparto quedarían suites sin correr y el check saldría verde.
#   6. Las pruebas solo se saltan en el push que solo compila, nunca por otra condición.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
REAL="$AQUI/../../.github/workflows/qa.yml"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

fallos=0
ok()   { echo "  ok  $1"; }
mal()  { echo "  MAL $1"; fallos=$((fallos + 1)); }

# El comprobador. Sale 0 si el fichero cumple las cuatro reglas; 1 con un motivo por línea.
# Python de la biblioteca estándar, por sangría y sin PyYAML: la Mac no lo trae y el runner Linux
# no lo garantiza. El workflow es YAML de bloque con sangría de 2, así que basta.
comprobar() {
  python3 - "$1" <<'PY'
import re, sys

lineas = open(sys.argv[1], encoding="utf-8").read().splitlines()

def bloque(nombre):
    """Líneas del job `nombre`: desde `  nombre:` hasta la siguiente clave de job (sangría 2)."""
    ini = next((i for i, l in enumerate(lineas) if l == f"  {nombre}:"), None)
    if ini is None:
        return None
    fin = next((i for i in range(ini + 1, len(lineas))
                if re.match(r"^  [A-Za-z0-9_-]+:\s*$", lineas[i])), len(lineas))
    return lineas[ini:fin]

job = bloque("unit")
final = bloque("tests")
if job is None:
    print("no hay job `unit`"); sys.exit(1)
if final is None:
    print("no hay job `tests`"); sys.exit(1)

# Pasos: cada `      - ` (sangría 6) abre uno; sigue mientras haya sangría 8 o líneas vacías.
def pasos_de(job):
    pasos, actual = [], None
    for l in job:
        if re.match(r"^      - ", l):
            actual = [l]; pasos.append(actual)
        elif actual is not None and (l.startswith("        ") or l.strip() == ""):
            actual.append(l)
        elif not l.lstrip().startswith("#"):
            actual = None
    return pasos

pasos = pasos_de(job)

def campo(paso, nombre):
    for l in paso:
        if l.lstrip().startswith("#"):
            continue
        m = re.match(r"^      (?:- |  )" + re.escape(nombre) + r":\s*(.*)$", l)
        if m:
            return m.group(1).strip()
    return None

def cuerpo(paso):
    return "\n".join(l for l in paso if not l.lstrip().startswith("#"))

motivos = []
IDS = ("unit_pure", "unit_pure_2", "unit_context", "unit_pure_b", "unit_context_b")
# Un `run: *ancla` corre lo que diga su `run: &ancla |`.
anclas = {m.group(1): cuerpo(p) for p in pasos if (m := re.search(r"^        run: &(\w+) \|$", cuerpo(p), re.M))}
def corre(paso):
    alias = re.fullmatch(r"\*(\w+)", campo(paso, "run") or "")
    return anclas.get(alias.group(1), "") if alias else cuerpo(paso)
de_test = [p for p in pasos if re.search(r"test-without-building|ci-reintentar-rojos\.sh", corre(p))]
if len(de_test) < 5:
    motivos.append(f"solo {len(de_test)} paso(s) de test en el job `unit` (se esperan al menos 5)")

for p in de_test:
    nombre = campo(p, "id") or campo(p, "name") or "?"
    coe = campo(p, "continue-on-error")
    if coe is not None and coe.lower() != "false":
        motivos.append(f"`{nombre}` lleva continue-on-error: {coe}")
    if "-retry-tests-on-failure" in cuerpo(p):
        motivos.append(f"`{nombre}` repite la suite entera con -retry-tests-on-failure")

ids = {campo(p, "id"): p for p in pasos if campo(p, "id")}
for requerido in IDS:
    if requerido not in ids:
        motivos.append(f"falta el paso `id: {requerido}`")
    elif not any(ids[requerido] is p for p in de_test):
        motivos.append(f"`{requerido}` ya no corre tests")

if "unit_context" in ids:
    cond = (campo(ids["unit_context"], "if") or "").replace(" ", "")
    if "!cancelled()" not in cond:
        motivos.append("`unit_context` no lleva `if:` con !cancelled(): un rojo de pure-logic lo saltaría")

# 5. El veredicto.
def clave_job(job, nombre):
    for l in job:
        m = re.match(r"^    " + re.escape(nombre) + r":\s*(.*)$", l)
        if m:
            return m.group(1).strip()
    return None

needs = clave_job(final, "needs") or ""
if not re.search(r"\bunit\b", needs):
    motivos.append(f"el job `tests` no espera a `unit` (needs: {needs or 'nada'})")
# Por el `run:`, no por el nombre del paso: el nombre también cita el script.
veredicto = [p for p in pasos_de(final) if re.search(r"ci-unit-resultado\.sh", campo(p, "run") or "")]
if not veredicto:
    motivos.append("el job `tests` ya no corre `ci-unit-resultado.sh`: su verde no diría nada")
for p in veredicto:
    coe = campo(p, "continue-on-error")
    if coe is not None and coe.lower() != "false":
        motivos.append(f"el veredicto lleva continue-on-error: {coe}")
texto_job = "\n".join(l for l in job if not l.lstrip().startswith("#"))
texto_final = "\n".join(l for l in final if not l.lstrip().startswith("#"))
for paso, reparto in (("unit_pure", "1 2"), ("unit_pure_2", "2 2"), ("unit_context", "contexto"),
                      ("unit_pure_b", "1 2"), ("unit_context_b", "contexto")):
    if paso in ids and f"seleccion=$(bash qa/scripts/ci-unit-tandas.sh {reparto})" not in corre(ids[paso]):
        motivos.append(f"`{paso}` no corre el reparto `{reparto}`: quedarían suites sin correr")
if not re.search(r"^      build: \$\{\{ steps\.build\.outcome \}\}$", texto_job, re.M):
    motivos.append("el job `unit` no expone `build` desde steps.build.outcome: el push que solo compila no se juzga")
if not re.search(r'^          TANDAS: "1 2"$', texto_final, re.M):
    motivos.append("el veredicto no mira las dos mitades (TANDAS)")
for var, fuente in (("BUILD", "outputs.build"), ("UNIT", "outcome"), ("PURE_1", "outputs.pure_1"),
                    ("PURE_2", "outputs.pure_2"), ("CONTEXTO", "outputs.contexto")):
    if not re.search(rf"^          {var}: \$\{{\{{ steps\.piezas\.{re.escape(fuente)} \}}\}}$", texto_final, re.M):
        motivos.append(f"el veredicto no lee {var} de steps.piezas.{fuente}")
piezas = next((p for p in pasos_de(final) if campo(p, "id") == "piezas"), None)
if piezas is None or not re.search(r"^python3 qa/scripts/ci-unit-relevo\.py veredicto( --tope [0-9]+)?$", campo(piezas, "run") or ""):
    motivos.append("`tests` no pregunta qué corrió cada Mac")
elif campo(piezas, "continue-on-error"):
    motivos.append("`piezas` lleva continue-on-error")
ayudante = bloque("unit-ayudante") or []
if not any(l.rstrip() == "    steps: *pasos_unit" for l in ayudante):
    motivos.append("el ayudante no corre los mismos pasos que `unit`")

# 6. Cuándo se saltan.
PRIMERA = ["env.MITAD=='1'", "steps.libre_1.outputs.correr!='no'"]
AL_FINAL = ["env.MITAD=='2'", "steps.libre_1b.outputs.correr!='no'"]
DE_CADA_UNO = {"unit_pure": PRIMERA, "unit_context": PRIMERA, "unit_pure_2": ["steps.libre_2.outputs.correr!='no'"],
               "unit_pure_b": AL_FINAL, "unit_context_b": AL_FINAL}
for requerido in IDS:
    cond = campo(ids[requerido], "if") if requerido in ids else None
    resto = re.sub(r"\s", "", cond or "").replace("${{", "").replace("}}", "")
    for permitido in (*DE_CADA_UNO[requerido], "needs.changes.outputs.solo_compila!='true'", "!cancelled()", "steps.build.outcome=='success'"):
        resto = resto.replace(permitido, "")
    if resto.replace("&&", ""):
        motivos.append(f"`{requerido}` se salta por otra condición: {cond}")

for m in motivos:
    print(m)
sys.exit(1 if motivos else 0)
PY
}

pasa() {
  local f="$1" etiqueta="$2" salida
  if salida="$(comprobar "$f" 2>&1)"; then ok "$etiqueta"; else mal "$etiqueta — $salida"; fi
}
# Tiene que fallar, y por el motivo esperado: caer por otro dejaría vivo al mutante sin saberlo.
cae() {
  local f="$1" etiqueta="$2" esperado="$3" salida
  if salida="$(comprobar "$f" 2>&1)"; then
    mal "$etiqueta — el comprobador lo dio por bueno"
  elif ! grep -qF -- "$esperado" <<< "$salida"; then
    mal "$etiqueta — cayó por otro motivo: $salida"
  else
    ok "$etiqueta"
  fi
}

# Copia del qa.yml real con una línea insertada tras, borrada o cambiada en la primera que case.
# Si el patrón no casa, el mutante no existe: eso es un MAL, no un verde.
mutar() {
  local destino="$1" modo="$2" patron="$3" texto="${4:-}"
  [ "$modo" != cambia_tras ] || texto="$4"$'\n'"$5"
  python3 - "$REAL" "$T/$destino" "$modo" "$patron" "$texto" <<'PY'
import re, sys
src, dst, modo, patron, texto = sys.argv[1:]
lineas = open(src, encoding="utf-8").read().split("\n")
i = next((i for i, l in enumerate(lineas) if re.search(patron, l)), None)
if i is None:
    sys.exit(3)
if modo == "tras":
    lineas.insert(i + 1, texto)
elif modo == "cambia_tras":  # patron y, en texto, «patrón de la línea, salto, texto nuevo»: la primera que case después
    sub, nuevo = texto.split("\n", 1)
    k = next((k for k in range(i + 1, len(lineas)) if re.search(sub, lineas[k])), None)
    if k is None:
        sys.exit(3)
    lineas[k] = nuevo
elif modo == "borra":
    del lineas[i]
else:
    lineas[i] = texto
open(dst, "w", encoding="utf-8").write("\n".join(lineas))
PY
}

echo "qa.yml real"
pasa "$REAL" "los pasos de unit bloquean y tests es su veredicto"

echo "mutantes"
caso() {  # caso <etiqueta> <motivo esperado | PASA> <args de mutar…>
  local etiqueta="$1" esperado="$2"; shift 2
  if ! mutar "m.yml" "$@"; then mal "$etiqueta — el patrón del mutante ya no casa en qa.yml"; return; fi
  if [ "$esperado" = "PASA" ]; then pasa "$T/m.yml" "$etiqueta"; else cae "$T/m.yml" "$etiqueta" "$esperado"; fi
}

caso "continue-on-error en pure-logic"    "continue-on-error: true" \
  tras '^        id: unit_pure$' '        continue-on-error: true'
caso "continue-on-error en context-based" "continue-on-error: true" \
  tras '^        id: unit_context$' '        continue-on-error: true'
caso "continue-on-error como expresión"   'continue-on-error: ${{' \
  tras '^        id: unit_pure$' "        continue-on-error: \${{ github.event_name == 'pull_request' }}"
caso "continue-on-error: false explícito sigue valiendo" PASA \
  tras '^        id: unit_pure$' '        continue-on-error: false'
caso "context-based sin if: !cancelled()" 'no lleva `if:` con !cancelled()' \
  cambia_tras '^        id: unit_context$' '^        if: ' "        if: \${{ env.MITAD == '1' && steps.build.outcome == 'success' }}"
caso "-retry-tests-on-failure en un paso de test" "-retry-tests-on-failure" \
  tras '^            -parallel-testing-enabled NO \\$' '            -retry-tests-on-failure \\'
caso "renombrar el id de context-based"   'falta el paso `id: unit_context`' \
  cambia '^        id: unit_context$' '        id: unit_otro'

caso "continue-on-error en el veredicto"    "el veredicto lleva continue-on-error" \
  tras '^        id: veredicto$' '        continue-on-error: true'
caso "el veredicto ya no corre el script"   "ya no corre" \
  cambia '^        run: bash qa/scripts/ci-unit-resultado\.sh$' '        run: echo verde'
caso "tests deja de esperar a unit"         'no espera a `unit`' \
  cambia '^    needs: \[changes, unit\]$' '    needs: [changes]'
caso "la segunda mitad corre solo una parte" 'no corre el reparto `2 2`' \
  cambia 'ci-unit-tandas\.sh 2 2\)' '          seleccion=$(bash qa/scripts/ci-unit-tandas.sh 2 3)'
caso "la segunda mitad se salta sin que la corra nadie" "se salta por otra condición" \
  cambia "steps\.libre_2\.outputs\.correr != 'no'" "        if: \${{ !cancelled() && env.MITAD == '2' }}"
caso "el ayudante deja de correr la primera cuando falta unit" 'falta el paso `id: unit_pure_b`' \
  cambia '^        id: unit_pure_b$' '        id: otro'
caso "el ayudante corre otra cosa en la primera" 'no corre el reparto `1 2`' \
  cambia '^        run: \*correr_mitad_1$' '        run: *correr_contexto'
caso "tests no pregunta qué corrió cada Mac" 'no pregunta qué corrió cada Mac' \
  cambia 'ci-unit-relevo\.py veredicto' '        run: echo pure_2=success >> "$GITHUB_OUTPUT"'
caso "tests da por buena la pregunta fallida" '`piezas` lleva continue-on-error' \
  tras '^        id: piezas$' '        continue-on-error: true'
caso "el veredicto da por buena la segunda mitad" "no lee PURE_2" \
  cambia '^          PURE_2: ' '          PURE_2: success'
caso "el veredicto solo mira la primera mitad" "no mira las dos mitades" \
  cambia '^          TANDAS: ' '          TANDAS: "1"'
caso "pure-logic se salta en los PR"        "se salta por otra condición" \
  tras '^        id: unit_pure$' "        if: \${{ github.event_name != 'pull_request' }}"
caso "el veredicto no mira pure-logic"      "no lee PURE_1" \
  cambia '^          PURE_1: ' '          PURE_1: success'

echo
if [ "$fallos" -eq 0 ]; then
  echo "ci-unit-bloqueante: todo en orden"
else
  echo "ci-unit-bloqueante: $fallos caso(s) MAL"
  exit 1
fi
