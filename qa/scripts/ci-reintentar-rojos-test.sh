#!/usr/bin/env bash
# Banco de qa/scripts/ci-reintentar-rojos.sh. No compila ni toca ningún simulador: sustituye
# `xcodebuild` y `xcrun` por falsos que leen el escenario de un directorio temporal.
#
#   bash qa/scripts/ci-reintentar-rojos-test.sh
#
# Cada escenario da, por vuelta k, un exit (`exit.k`) y el árbol de casos que el `.xcresult`
# de esa vuelta devolvería (`casos.k`: líneas «Resultado<TAB>Suite/test()»; `ILEGIBLE` si
# xcresulttool debe fallar, `RARO` si debe devolver un JSON sin `testNodes`).
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$AQUI/ci-reintentar-rojos.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# xcodebuild falso: apunta los argumentos de cada llamada, crea el bundle en -resultBundlePath
# con el JSON que toca y sale con el exit de esa vuelta.
cat > "$T/xcodebuild" <<'FAKE'
#!/usr/bin/env bash
D="$ESCENARIO"
n=$(cat "$D/n" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$D/n"
printf '%s\n' "$@" > "$D/args.$n"
rb=""; prev=""
for a in "$@"; do [ "$prev" = "-resultBundlePath" ] && rb="$a"; prev="$a"; done
[ -n "$rb" ] || { echo "falso: sin -resultBundlePath" >&2; exit 9; }
[ -e "$rb" ] && { echo "falso: el bundle ya existe" >&2; exit 9; }
# `cuelga.N`: esa vuelta no ejecuta nada y no termina (la máquina atascada). `lenta.N`: la primera
# prueba sale enseguida y la vuelta tarda más que el corte (una prueba lenta, que no se toca).
if [ -f "$D/cuelga.$n" ]; then echo "◇ Test run started."; exec sleep 60; fi
if [ -f "$D/lenta.$n" ]; then echo "◇ Test a() started."; sleep 4; fi
mkdir -p "$rb"
c="$D/casos.$n"
if [ -f "$c" ] && [ "$(cat "$c")" = "ILEGIBLE" ]; then :
elif [ -f "$c" ] && [ "$(cat "$c")" = "RARO" ]; then echo '{"devices":[]}' > "$rb/tests.json"
else
  python3 -I - "$c" > "$rb/tests.json" <<'PY'
import json, sys, os
casos = []
p = sys.argv[1]
if os.path.exists(p):
    for l in open(p):
        l = l.rstrip("\n")
        if not l: continue
        res, ident = l.split("\t", 1)
        casos.append({"nodeType": "Test Case", "name": ident.split("/")[-1],
                      "nodeIdentifier": ident, "result": res, "children": []})
print(json.dumps({"testNodes": [{"nodeType": "Test Plan", "name": "Yala Dev", "children": [
    {"nodeType": "Unit test bundle", "name": "YalaTests", "children": casos}]}]}))
PY
fi
exit "$(cat "$D/exit.$n" 2>/dev/null || echo 0)"
FAKE
# xcrun falso: solo sabe `xcresulttool get test-results tests --path P --compact`.
cat > "$T/xcrun" <<'FAKE'
#!/usr/bin/env bash
[ "$1 $2 $3 $4 $5" = "xcresulttool get test-results tests --path" ] || { echo "xcrun falso: $*" >&2; exit 9; }
[ -f "$6/tests.json" ] || { echo "xcresulttool falso: ilegible" >&2; exit 1; }
cat "$6/tests.json"
FAKE
chmod +x "$T/xcodebuild" "$T/xcrun"

fallos=0
TAB=$'\t'
# caso <nombre> <exit esperado> <llamadas esperadas> <rojos esperados> <rescatados esperados> [-- opciones extra]
# Antes de llamarlo, prepara el escenario con `vuelta <k> <exit> <casos...>`.
prepara() { E="$T/$1"; mkdir -p "$E"; }
vuelta() { local k="$1" ex="$2"; shift 2; echo "$ex" > "$E/exit.$k"; printf '%s\n' "$@" > "$E/casos.$k"; }
caso() {
  local nombre="$1" ex_esp="$2" llam_esp="$3" rojos_esp="$4" resc_esp="$5"; shift 5
  : > "$E/out"
  ESCENARIO="$E" XCODEBUILD="$T/xcodebuild" XCRUN="$T/xcrun" GITHUB_OUTPUT="$E/out" \
    bash "$SCRIPT" --dir "$E/rb" "$@" -- test-without-building -scheme "Yala Dev" -parallel-testing-enabled NO \
      --- -only-testing:YalaTests -skip-testing:YalaTests/Ctx > "$E/log" 2>&1
  local ex=$? llam rojos resc
  llam=$(cat "$E/n" 2>/dev/null || echo 0)
  # En `$GITHUB_OUTPUT` gana la última línea de cada clave: el script publica dos veces.
  rojos="$(sed -n 's/^rojos=//p' "$E/out" | tail -n 1)"; resc="$(sed -n 's/^rescatados=//p' "$E/out" | tail -n 1)"
  if [ "$ex" = "$ex_esp" ] && [ "$llam" = "$llam_esp" ] && [ "$rojos" = "$rojos_esp" ] && [ "$resc" = "$resc_esp" ]; then
    echo "ok   $nombre"
  else
    echo "FALLO $nombre: exit $ex (esp $ex_esp), llamadas $llam (esp $llam_esp)"
    # Llaves obligatorias: bash 3.2 lee los bytes de «»" pegados a un $nombre como parte del nombre.
    echo "      rojos «${rojos}» (esp «${rojos_esp}»), rescatados «${resc}» (esp «${resc_esp}»)"
    sed 's/^/      | /' "$E/log" | tail -15
    fallos=$((fallos+1))
  fi
}
args_de() { cat "$T/$1/args.$2"; }
afirma() { # afirma <descripción> <comando...>
  local d="$1"; shift
  if "$@"; then echo "ok   $d"; else echo "FALLO $d"; fallos=$((fallos+1)); fi
}

# 1. Verde a la primera: una sola vuelta, nada que repetir.
prepara verde
vuelta 1 0 "Passed${TAB}A/a()" "Passed${TAB}A/b()"
caso verde 0 1 "" ""
afirma "verde: la primera vuelta lleva la selección y no -retry" \
  bash -c 'grep -qx -- "-only-testing:YalaTests" "$0" && grep -qx -- "-skip-testing:YalaTests/Ctx" "$0" && ! grep -q -- "-retry-tests-on-failure" "$0"' "$T/verde/args.1"
afirma "verde: cuenta los casos de la primera vuelta" grep -qx "tests_primera=2" "$T/verde/out"

# 2. El flaky: rojo en la primera, verde al repetirlo solo.
prepara flaky
vuelta 1 65 "Passed${TAB}A/a()" "Failed${TAB}Spike/eje4b()" "Passed${TAB}B/c()"
vuelta 2 0 "Passed${TAB}Spike/eje4b()"
caso flaky 0 2 "" "YalaTests/Spike/eje4b()"
afirma "flaky: la repetición pide SOLO el rojo, sin la selección de la primera" \
  bash -c 'grep -qx -- "-only-testing:YalaTests/Spike/eje4b()" "$0" && ! grep -qx -- "-only-testing:YalaTests" "$0" && ! grep -q -- "-skip-testing" "$0" && [ "$(grep -c -- "-only-testing" "$0")" = 1 ]' "$T/flaky/args.2"
afirma "flaky: la repetición conserva los argumentos comunes" \
  bash -c 'grep -qx -- "-parallel-testing-enabled" "$0" && grep -qx -- "test-without-building" "$0"' "$T/flaky/args.2"
afirma "flaky: lo anota como rescatado" grep -q "::warning title=Rescatado al repetirlo::YalaTests/Spike/eje4b()" "$T/flaky/log"

# 3. Rojo determinista: tres vueltas, y la tercera sigue siendo solo ese test.
prepara determinista
vuelta 1 65 "Passed${TAB}A/a()" "Failed${TAB}Copy/idioma()"
vuelta 2 65 "Failed${TAB}Copy/idioma()"
vuelta 3 65 "Failed${TAB}Copy/idioma()"
caso determinista 1 3 "YalaTests/Copy/idioma()" ""
afirma "determinista: el error nombra el test" grep -q "::error title=Test en rojo::YalaTests/Copy/idioma()" "$T/determinista/log"

# 4. Dos rojos: uno se rescata en la 2.ª y la 3.ª repite solo el otro.
prepara dos
vuelta 1 65 "Failed${TAB}A/x()" "Failed${TAB}B/y(n:)" "Passed${TAB}C/z()"
vuelta 2 65 "Passed${TAB}A/x()" "Failed${TAB}B/y(n:)"
vuelta 3 65 "Failed${TAB}B/y(n:)"
caso dos 1 3 "YalaTests/B/y(n:)" "YalaTests/A/x()"
afirma "dos: los rojos de la 1.ª vuelta se publican ANTES de repetir (por si se corta)" \
  bash -c '[ "$(sed -n "s/^rojos=//p" "$0" | head -n 1)" = "YalaTests/A/x(); YalaTests/B/y(n:)" ]' "$T/dos/out"
afirma "dos: la 3.ª vuelta repite solo el que seguía rojo" \
  bash -c '[ "$(grep -c -- "-only-testing" "$0")" = 1 ] && grep -qx -- "-only-testing:YalaTests/B/y(n:)" "$0"' "$T/dos/args.3"

# 5. La repetición sale exit 0 pero NO ejecutó el test (medido: un -only-testing que no casa da
#    exit 0 con cero tests). Eso no es un rescate.
prepara fantasma
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0
vuelta 3 0
caso fantasma 1 3 "YalaTests/A/x()" ""

# 6. Caída segura: el .xcresult de la primera vuelta no se puede leer → sin reintento.
prepara ilegible
vuelta 1 65 "ILEGIBLE"
caso ilegible 65 1 "(sin identificar: xcodebuild salió con 65 y el .xcresult no nombra ningún caso rojo — mira el log)" ""

# 7. Caída segura: formato inesperado (sin testNodes) → sin reintento.
prepara raro
vuelta 1 65 "RARO"
caso raro 65 1 "(sin identificar: xcodebuild salió con 65 y el .xcresult no nombra ningún caso rojo — mira el log)" ""

# 8. Caída segura: exit ≠ 0 sin ningún caso rojo (fallo de lanzamiento) → sin reintento.
prepara sin_casos_rojos
vuelta 1 70 "Passed${TAB}A/a()"
caso sin_casos_rojos 70 1 "(sin identificar: xcodebuild salió con 70 y el .xcresult no nombra ningún caso rojo — mira el log)" ""

# 9. Caída segura: más rojos que el tope → sin reintento, pero nombrados.
prepara demasiados
vuelta 1 65 "Failed${TAB}A/a()" "Failed${TAB}A/b()" "Failed${TAB}A/c()"
caso demasiados 65 1 "YalaTests/A/a(); YalaTests/A/b(); YalaTests/A/c() … (3 en total)" "" --max-rojos 2

# 10. La repetición no se puede leer: lo pendiente se queda en rojo y no se sigue.
prepara repeticion_ilegible
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "ILEGIBLE"
caso repeticion_ilegible 1 2 "YalaTests/A/x()" ""

# 11. --vueltas 1: un rojo es un rojo, sin repetir.
prepara una_vuelta
vuelta 1 65 "Failed${TAB}A/x()"
caso una_vuelta 1 1 "YalaTests/A/x()" "" --vueltas 1

# 12. Un --dir reusado (otra corrida en la misma máquina) trae los bundles de antes, y xcodebuild
#     se niega a escribir sobre un -resultBundlePath que ya existe: el script los aparta él.
prepara reusado
mkdir -p "$E/rb/vuelta-1.xcresult" "$E/rb/vuelta-2.xcresult"
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "Passed${TAB}A/x()"
caso reusado 0 2 "" "YalaTests/A/x()"

# 14-19. El simulador no arranca el runner (run 38969099625, 16-oct): `xcodebuild` sale con 65,
#     no corre ningún test y el `.xcresult` trae un caso `Failed` cuyo identificador es el TEXTO
#     del error. Antes se repetía como si fuera un test: `-only-testing:YalaTests/Yala encountered
#     an error`, 0 tests, paso en rojo. Ahora se relanza la selección entera.
ERR="Yala encountered an error"
sin_pseudo() { ! grep -q -- "encountered" "$@"; }

# 14. Arranca a la segunda: la vuelta 2 es la selección ENTERA y sale verde.
prepara arranque_fallido
vuelta 1 65 "Failed${TAB}${ERR}"
vuelta 2 0 "Passed${TAB}A/a()" "Passed${TAB}A/b()"
caso arranque_fallido 0 2 "" "(arranque fallido x1)"
afirma "arranque: la vuelta 2 relanza la selección entera, no el pseudo-caso" \
  bash -c 'grep -qx -- "-only-testing:YalaTests" "$0" && grep -qx -- "-skip-testing:YalaTests/Ctx" "$0" && ! grep -q encountered "$0"' "$T/arranque_fallido/args.2"
afirma "arranque: lo anota como infraestructura rescatada" grep -q "::warning title=Arranque fallido rescatado::" "$T/arranque_fallido/log"
afirma "arranque: tests_primera dice que la 1.ª vuelta no corrió nada" grep -qx "tests_primera=0" "$T/arranque_fallido/out"

# 15. Arranca a la segunda con un rojo dentro: la tercera repite SOLO ese rojo.
prepara arranque_y_rojo
vuelta 1 65 "Failed${TAB}${ERR}"
vuelta 2 65 "Passed${TAB}A/a()" "Failed${TAB}A/x()"
vuelta 3 0 "Passed${TAB}A/x()"
caso arranque_y_rojo 0 3 "" "YalaTests/A/x()"
afirma "arranque y rojo: la 3.ª vuelta repite solo el rojo real" \
  bash -c '[ "$(grep -c -- "-only-testing" "$0")" = 1 ] && grep -qx -- "-only-testing:YalaTests/A/x()" "$0"' "$T/arranque_y_rojo/args.3"

# 16. No arranca nunca: rojo con un fallo de infraestructura explícito, sin repetir el pseudo.
prepara infraestructura
vuelta 1 65 "Failed${TAB}${ERR}"
vuelta 2 65 "Failed${TAB}${ERR}"
vuelta 3 65 "Failed${TAB}${ERR}"
caso infraestructura 65 3 "(fallo de infraestructura: 3 vuelta(s) sin correr ningún test — YalaTests/${ERR})" ""
afirma "infraestructura: ninguna vuelta pide el pseudo-caso" sin_pseudo "$T/infraestructura/args.1" "$T/infraestructura/args.2" "$T/infraestructura/args.3"
afirma "infraestructura: el error lo dice" grep -q "::error title=Fallo de infraestructura::" "$T/infraestructura/log"

# 17. Una relanzada que sale exit 0 con CERO tests tampoco es verde.
prepara arranque_vacio
vuelta 1 65 "Failed${TAB}${ERR}"
vuelta 2 0
caso arranque_vacio 1 2 "(fallo de infraestructura: 2 vuelta(s) sin correr ningún test)" "" --vueltas 2

# 18. El pseudo-caso junto a tests que sí corrieron: el rojo real se repite y se rescata, el
#     pseudo-caso no se repite y deja el paso en rojo (nada lo puede rescatar).
prepara pseudo_con_tests
vuelta 1 65 "Passed${TAB}A/a()" "Failed${TAB}A/x()" "Failed${TAB}${ERR}"
vuelta 2 0 "Passed${TAB}A/x()"
caso pseudo_con_tests 1 2 "YalaTests/${ERR}" "YalaTests/A/x()"
afirma "pseudo con tests: la repetición no lo pide" sin_pseudo "$T/pseudo_con_tests/args.2"

# 19. Solo el pseudo-caso rojo, con tests en verde: caída segura sin repetir nada, y lo nombra.
prepara solo_pseudo
vuelta 1 65 "Passed${TAB}A/a()" "Failed${TAB}${ERR}"
caso solo_pseudo 65 1 "(sin identificar: xcodebuild salió con 65 y el .xcresult no nombra ningún caso rojo — mira el log); YalaTests/${ERR}" ""

# 20. Una repetición de rojos con 0 tests se anota como infraestructura, no como rescate.
afirma "fantasma: la repetición sin tests se anota como infraestructura" \
  grep -q "::warning title=Repetición sin tests::" "$T/fantasma/log"

# 21-28. Cuarentena (2026-11-17): un rescate solo vale si la prueba está en la lista de 2.3.
# `cuarentena <fichero> <modo> <prueba…>` escribe una lista con esas entradas, del 10-nov.
cuarentena() {
  local f="$1" modo="$2"; shift 2
  python3 -I - "$f" "$modo" "$@" <<'PY'
import json, sys
f, modo, pruebas = sys.argv[1], sys.argv[2], sys.argv[3:]
json.dump({"_meta": {"modo": modo, "bloquearDesde": "2026-12-01", "caducidadDias": 14},
           "pruebas": [{"prueba": p, "dueno": "frank", "ticket": "t-" + str(i), "entrada": "2026-11-10",
                        "motivo": "banco"} for i, p in enumerate(pruebas)]}, open(f, "w"))
PY
}
export HOY=2026-11-17

# 21. Rescate de una prueba EN la lista: vale, y lo dice con dueño, ticket y días.
prepara cuar_dentro
cuarentena "$E/c.json" observar "YalaTests/Spike/eje4b()"
vuelta 1 65 "Failed${TAB}Spike/eje4b()"
vuelta 2 0 "Passed${TAB}Spike/eje4b()"
caso cuar_dentro 0 2 "" "YalaTests/Spike/eje4b()" --cuarentena "$E/c.json"
afirma "cuarentena dentro: aviso con dueño, ticket y día 7 de 14" \
  grep -q "::notice title=Rescatado en cuarentena::YalaTests/Spike/eje4b() está en cuarentena (dueño frank, ticket t-0, día 7 de 14)" "$T/cuar_dentro/log"
afirma "cuarentena dentro: fuera_cuarentena vacío" grep -qx "fuera_cuarentena=" "$T/cuar_dentro/out"

# 22. Rescate FUERA de la lista en observar: se anota en el PR y en el resumen; el paso sigue verde.
prepara cuar_observar
cuarentena "$E/c.json" observar "YalaTests/Otra/cosa()"
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "Passed${TAB}A/x()"
GITHUB_STEP_SUMMARY="$E/resumen" caso cuar_observar 0 2 "" "YalaTests/A/x()" --cuarentena "$E/c.json"
afirma "observar: anotación visible en el PR" \
  grep -q "::warning title=Rescate fuera de cuarentena (observar)::YalaTests/A/x()" "$T/cuar_observar/log"
afirma "observar: fuera_cuarentena lo nombra" grep -qx "fuera_cuarentena=YalaTests/A/x()" "$T/cuar_observar/out"
afirma "observar: sale en el resumen del job" grep -q '`YalaTests/A/x()`' "$T/cuar_observar/resumen"

# 23. Rescate fuera de la lista en bloquear: rojo, y el aviso de rojos lo nombra.
prepara cuar_bloquear
cuarentena "$E/c.json" bloquear "YalaTests/Otra/cosa()"
vuelta 1 65 "Failed${TAB}A/x()" "Failed${TAB}Otra/cosa()"
vuelta 2 0 "Passed${TAB}A/x()" "Passed${TAB}Otra/cosa()"
caso cuar_bloquear 1 2 "YalaTests/A/x() (rescatado fuera de la cuarentena)" "YalaTests/A/x(); YalaTests/Otra/cosa()" --cuarentena "$E/c.json"
afirma "bloquear: error con su título" grep -q "::error title=Rescate fuera de cuarentena::YalaTests/A/x()" "$T/cuar_bloquear/log"
afirma "bloquear: el que sí está en la lista no es error" \
  bash -c '! grep -q "::error title=Rescate fuera de cuarentena::YalaTests/Otra" "$0"' "$T/cuar_bloquear/log"

# 24. Una entrada de SUITE cubre sus casos; un prefijo sin «/» no cubre otra suite.
prepara cuar_suite
cuarentena "$E/c.json" bloquear "YalaTests/Spike"
vuelta 1 65 "Failed${TAB}Spike/eje4b()" "Failed${TAB}SpikeDos/y()"
vuelta 2 0 "Passed${TAB}Spike/eje4b()" "Passed${TAB}SpikeDos/y()"
caso cuar_suite 1 2 "YalaTests/SpikeDos/y() (rescatado fuera de la cuarentena)" "YalaTests/Spike/eje4b(); YalaTests/SpikeDos/y()" --cuarentena "$E/c.json"

# 25. Sin fichero (el CI del PR que crea la cuarentena: aún no está en 2.3): lista vacía, observar.
prepara cuar_ausente
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "Passed${TAB}A/x()"
caso cuar_ausente 0 2 "" "YalaTests/A/x()" --cuarentena "$E/no-existe.json"
afirma "ausente: lo dice y anota el rescate en observar" \
  bash -c 'grep -q "::warning title=Cuarentena ausente::" "$0" && grep -q "Rescate fuera de cuarentena (observar)" "$0"' "$T/cuar_ausente/log"

# 26. Fichero ilegible (el fetch de 2.3 falló): error visible, pero en observar no frena.
prepara cuar_ilegible
printf 'ILEGIBLE' > "$E/c.json"
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "Passed${TAB}A/x()"
caso cuar_ilegible 0 2 "" "YalaTests/A/x()" --cuarentena "$E/c.json"
afirma "ilegible: error con su título, y el rescate se anota en observar" \
  bash -c 'grep -q "::error title=Cuarentena ilegible::" "$0" && grep -q "Rescate fuera de cuarentena (observar)::YalaTests/A/x()" "$0"' "$T/cuar_ilegible/log"

# 26 bis. Ilegible con `CUARENTENA_ILEGIBLE=bloquear` (lo que pone el workflow al promover, 2026-12-03):
# lista vacía EN BLOQUEAR, así que el rescate es un rojo. Un fichero roto no apaga la cuarentena.
prepara cuar_ilegible_bloquea
printf 'ILEGIBLE' > "$E/c.json"
vuelta 1 65 "Failed${TAB}A/x()"
vuelta 2 0 "Passed${TAB}A/x()"
CUARENTENA_ILEGIBLE=bloquear caso cuar_ilegible_bloquea 1 2 "YalaTests/A/x() (rescatado fuera de la cuarentena)" "YalaTests/A/x()" --cuarentena "$E/c.json"
afirma "ilegible y bloquear: el error dice el modo y el rescate es rojo" \
  bash -c 'grep -q "::error title=Cuarentena ilegible::.*en modo bloquear" "$0" && grep -q "::error title=Rescate fuera de cuarentena::YalaTests/A/x()" "$0"' "$T/cuar_ilegible_bloquea/log"

# 26 ter. Un valor de `CUARENTENA_ILEGIBLE` que no es observar ni bloquear: llamada mal formada.
prepara cuar_ilegible_mal
CUARENTENA_ILEGIBLE=si caso cuar_ilegible_mal 2 0 "" "" --cuarentena "$E/c.json"

# 27. Un arranque fallido rescatado no pasa por la cuarentena: es infraestructura.
prepara cuar_arranque
cuarentena "$E/c.json" bloquear "YalaTests/Otra/cosa()"
vuelta 1 65 "Failed${TAB}${ERR}"
vuelta 2 0 "Passed${TAB}A/a()"
caso cuar_arranque 0 2 "" "(arranque fallido x1)" --cuarentena "$E/c.json"

# 28. Verde a la primera con cuarentena en bloquear: nada que juzgar, ni lee el fichero.
prepara cuar_verde
printf 'ILEGIBLE' > "$E/c.json"
vuelta 1 0 "Passed${TAB}A/a()"
caso cuar_verde 0 1 "" "" --cuarentena "$E/c.json"
afirma "verde: no avisa de una cuarentena que no necesitó" bash -c '! grep -q "Cuarentena" "$0"' "$T/cuar_verde/log"
unset HOY

# 29-33. Corte sin primera prueba (2026-12-17, YAL-556).
export ESPERA_MIRA=1 ESPERA_KILL=0
prepara corte_rescatado
touch "$E/cuelga.1"; vuelta 2 0 "Passed${TAB}A/a()"
caso corte_rescatado 0 2 "" "(arranque fallido x1)" --primera-prueba 2 --tras-corte "echo reinicio > '$E/reinicio'"
afirma "corte: dice el motivo y los segundos" grep -q "::warning title=Vuelta cortada sin pruebas::La vuelta 1 llevaba [0-9]* s" "$T/corte_rescatado/log"
afirma "corte: reinicia entre vueltas" test -s "$T/corte_rescatado/reinicio"
afirma "corte: la vuelta 2 es la selección entera" grep -qx -- "-only-testing:YalaTests" "$T/corte_rescatado/args.2"
# Nunca verde sin pruebas: si todas las vueltas se cortan, rojo de infraestructura.
prepara corte_siempre
touch "$E/cuelga.1" "$E/cuelga.2"
caso corte_siempre 124 2 "(fallo de infraestructura: 2 vuelta(s) sin correr ningún test)" "" --vueltas 2 --primera-prueba 2
# Una prueba lenta después de la primera no se corta.
prepara corte_lenta
touch "$E/lenta.1"; vuelta 1 0 "Passed${TAB}A/a()"
caso corte_lenta 0 1 "" "" --primera-prueba 2
# Con el corte puesto, un rojo real conserva su código y se repite solo.
prepara corte_rojo
touch "$E/lenta.1" "$E/cuelga.2"; vuelta 1 65 "Failed${TAB}A/x()"; vuelta 3 0 "Passed${TAB}A/x()"
caso corte_rojo 0 3 "" "YalaTests/A/x()" --primera-prueba 2
afirma "corte: una repetición cortada no rescata nada" grep -q "::warning title=Repetición sin tests::" "$T/corte_rojo/log"
# Tras el corte, la vuelta siguiente va al simulador que imprima --tras-corte; la primera, al de siempre.
prepara corte_otro_sim
touch "$E/cuelga.1"; vuelta 2 0 "Passed${TAB}A/a()"
: > "$E/out"
ESCENARIO="$E" XCODEBUILD="$T/xcodebuild" XCRUN="$T/xcrun" GITHUB_OUTPUT="$E/out" bash "$SCRIPT" --dir "$E/rb" \
  --primera-prueba 2 --al-cortar "echo FOTO" --tras-corte "echo udid=NUEVO" -- test-without-building \
  -destination "platform=iOS Simulator,id=VIEJO" --- -only-testing:YalaTests > "$E/log" 2>&1
afirma "corte: sale en verde en el otro simulador" test $? = 0
afirma "corte: la vuelta 1 iba al viejo y la 2 va al nuevo" \
  bash -c 'grep -qx "platform=iOS Simulator,id=VIEJO" "$0.1" && grep -qx "platform=iOS Simulator,id=NUEVO" "$0.2"' "$E/args"
afirma "corte: la foto de la máquina queda en el log" grep -qx FOTO "$E/log"
prepara corte_mal
caso corte_mal 2 0 "" "" --primera-prueba x
unset ESPERA_MIRA ESPERA_KILL

# 13. Llamada mal formada.
prepara mal
caso mal 2 0 "" "" --vueltas x
prepara mal_cuarentena
caso mal_cuarentena 2 0 "" "" --cuarentena ""

if [ "$fallos" -eq 0 ]; then
  echo "── ci-reintentar-rojos: todos los casos en verde."
else
  echo "── ci-reintentar-rojos: $fallos caso(s) en ROJO."
  exit 1
fi
