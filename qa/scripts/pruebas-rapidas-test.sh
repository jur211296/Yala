#!/bin/bash
# Banco de `qa/scripts/pruebas-rapidas.sh`: compilar una vez y reusar la compilación.
#
#   bash qa/scripts/pruebas-rapidas-test.sh
#
# **Nada de esto compila ni toca un simulador.** Monta un repo git de juguete con una copia del
# script y de `sim-lock.sh`, y pone delante del PATH un `xcodebuild` y un `xcrun` de mentira que
# anotan cada llamada. El lock del simulador va en un temporal (`YALA_SIM_LOCK`), así que el
# banco no hace cola con las sesiones de la máquina: sus `xcodebuild` falsos viven milisegundos y
# no terminan en ` test`, que es lo que busca el centinela `sim-libre.sh`.
#
# Lo que fija, y el porqué de cada caso está en la cabecera del script:
#   · reusa cuando la huella coincide, y recompila cuando cambia un `.swift`, aparece uno nuevo
#     o cambia el HEAD; un cambio en `docs/` no recompila
#   · un build fallido NO corre el binario anterior, ni en esa llamada ni en la siguiente
#   · rechaza el destino genérico, venga por `--sim`, por `--destino` o en los filtros
#   · `--solo-unitarias` filtra el build y un filtro de `YalaUITests` lo amplía
#   · clasifica la corrida: verde, cero casos, fallo de test, infraestructura
#   · apaga el simulador para compilar solo si nadie tiene el turno, y lo enciende para probar
#   · compila con el módulo de `YalaTests` vacío (espejo de `ci-swift-frontend.sh`) salvo con
#     `--con-modulo`; pasar a entero borra el módulo guardado, `probar --con-modulo` recompila si
#     lo guardado era vacío, y si el espejo no se monta compila entero y lo dice
#
# `PRUEBAS_RAPIDAS_SH=<ruta>` corre el banco contra otra copia del script: así se comprueba que
# cada caso sale rojo con su mutante.
#
# Exit: 0 = todos los casos pasan · 1 = alguno falla
set -u

RAIZ_REAL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="${PRUEBAS_RAPIDAS_SH:-$RAIZ_REAL/qa/scripts/pruebas-rapidas.sh}"
[ -f "$SCRIPT" ] || { echo "✘ no encuentro $SCRIPT" >&2; exit 1; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/pruebas-rapidas-test.XXXXXX")" || { echo "no se pudo crear el temporal" >&2; exit 1; }
TMP="$(cd "$TMP" && pwd)"   # TMPDIR acaba en «/»: sin esto la ruta lleva «//» y no casa con la del script
trap 'rm -rf "$TMP"' EXIT

UDID="11111111-2222-3333-4444-555555555555"
REPO="$TMP/repo"
LLAMADAS="$TMP/llamadas"
ESTADO_SIM="$TMP/estado-sim"

# ── Repo de juguete ──────────────────────────────────────────────────────────────────────
mkdir -p "$REPO/qa/scripts" "$REPO/Yala" "$REPO/docs" "$TMP/bin"
cp "$SCRIPT" "$REPO/qa/scripts/pruebas-rapidas.sh"
cp "$RAIZ_REAL/qa/scripts/sim-lock.sh" "$REPO/qa/scripts/sim-lock.sh"
# Envoltorio del compilador de mentira: `--espejo DIR` deja un swift-frontend ejecutable en DIR.
# FALSO_ESPEJO_FALLA=1 lo hace fallar, como sin toolchain.
cat > "$REPO/qa/scripts/ci-swift-frontend.sh" <<'FALSO'
#!/bin/bash
[ "${FALSO_ESPEJO_FALLA:-0}" = 1 ] && { echo "ci-swift-frontend: no encuentro el toolchain" >&2; exit 1; }
[ "${1:-}" = --espejo ] || exit 1
mkdir -p "$2/usr/bin" && printf '#!/bin/bash\n' > "$2/usr/bin/swift-frontend" && chmod +x "$2/usr/bin/swift-frontend"
echo "$2/usr/bin/swift-frontend"
FALSO
echo 'let a = 1' > "$REPO/Yala/A.swift"
echo '# docs' > "$REPO/docs/nota.txt"
touch "$REPO/Secrets.xcconfig"
printf '.deriveddata/\nSecrets.xcconfig\n' > "$REPO/.gitignore"
(
  cd "$REPO" && git init -q && git config user.email banco@local && git config user.name banco \
    && git add -A && git commit -qm inicio
) || { echo "✘ no pude montar el repo de juguete" >&2; exit 1; }

# ── xcodebuild de mentira ────────────────────────────────────────────────────────────────
# Anota «<acción> <args>» y se comporta según FALSO_*:
#   FALSO_BUILD_FALLA=1  el build sale 65 con «TEST BUILD FAILED»
#   FALSO_CERO=1         la corrida sale 0 con «Executed 0 tests»
#   FALSO_TEST_FALLA=1   la corrida sale 65 con una línea de fallo
#   FALSO_INFRA=1        la corrida sale 65 sin línea de fallo (el runner no arrancó)
cat > "$TMP/bin/xcodebuild" <<'FALSO'
#!/bin/bash
accion=""; dd=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
  case "${args[$i]}" in
    build-for-testing|test-without-building|test) accion="${args[$i]}" ;;
    -derivedDataPath) dd="${args[$((i + 1))]}" ;;
  esac
done
echo "$accion $* FRONTEND=${SWIFT_DRIVER_SWIFT_FRONTEND_EXEC:-}" >> "$FALSO_LLAMADAS"
case "$accion" in
  build-for-testing)
    if [ "${FALSO_BUILD_FALLA:-0}" = 1 ]; then
      echo "Yala/A.swift:1:9: error: cannot find 'b' in scope"
      echo "** TEST BUILD FAILED **"; exit 65
    fi
    mkdir -p "$dd/Build/Products" "$dd/Build/Intermediates.noindex/Yala.build/Debug-iphonesimulator/YalaTests.build/Objects-normal/arm64"
    # Como el build de verdad: el módulo solo se vuelve a emitir si falta.
    m="$dd/Build/Intermediates.noindex/Yala.build/Debug-iphonesimulator/YalaTests.build/Objects-normal/arm64/YalaTests.swiftmodule"
    [ -f "$m" ] || echo modulo > "$m"
    echo '<plist/>' > "$dd/Build/Products/Yala Dev_iphonesimulator27.2-arm64.xctestrun"
    echo "** TEST BUILD SUCCEEDED **"; exit 0 ;;
  test-without-building)
    if [ "${FALSO_CERO:-0}" = 1 ]; then
      echo "Executed 0 tests, with 0 failures (0 unexpected) in 0.000 seconds"
      echo "** TEST EXECUTE SUCCEEDED **"; exit 0
    fi
    if [ "${FALSO_TEST_FALLA:-0}" = 1 ]; then
      echo "Test Case '-[YalaTests.MiSuite testUno]' failed (0.010 seconds)."
      echo "** TEST EXECUTE FAILED **"; exit 65
    fi
    if [ "${FALSO_INFRA:-0}" = 1 ]; then
      echo "Simulator device failed to launch com.jurgenschmidt.yala.dev. RequestDenied Busy"
      echo "** TEST EXECUTE FAILED **"; exit 65
    fi
    echo "◇ Test run started."
    echo "✔ Test run with 3 tests in 1 suite passed after 0.120 seconds."
    echo "** TEST EXECUTE SUCCEEDED **"; exit 0 ;;
esac
exit 0
FALSO

# ── xcrun de mentira: solo `simctl`, con el estado del simulador en un fichero ───────────
cat > "$TMP/bin/xcrun" <<'FALSO'
#!/bin/bash
[ "$1" = simctl ] || exit 0
shift
echo "simctl $*" >> "$FALSO_LLAMADAS"
case "$1" in
  list)
    printf '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-27-2":[{"name":"iPhone 17 Pro","udid":"%s","state":"%s","isAvailable":true}]}}\n' \
      "$FALSO_UDID" "$(cat "$FALSO_ESTADO_SIM")" ;;
  boot)     echo Booted > "$FALSO_ESTADO_SIM" ;;
  shutdown) echo Shutdown > "$FALSO_ESTADO_SIM" ;;
esac
exit 0
FALSO
chmod +x "$TMP/bin/xcodebuild" "$TMP/bin/xcrun"

export PATH="$TMP/bin:$PATH"
export FALSO_LLAMADAS="$LLAMADAS" FALSO_ESTADO_SIM="$ESTADO_SIM" FALSO_UDID="$UDID"
export YALA_SIM_LOCK="$TMP/simulador.lock"
export PRUEBAS_RAPIDAS_PAUSA=0
unset YALA_SIM_LOCK_HELD YALA_SIM_UDID PRUEBAS_RAPIDAS_DD PRUEBAS_RAPIDAS_FRONTEND SWIFT_DRIVER_SWIFT_FRONTEND_EXEC \
  FALSO_BUILD_FALLA FALSO_CERO FALSO_TEST_FALLA FALSO_INFRA FALSO_ESPEJO_FALLA
echo Shutdown > "$ESTADO_SIM"

PR="$REPO/qa/scripts/pruebas-rapidas.sh"
FILTRO="-only-testing:YalaTests/MiSuite"

PASA=0
FALLA=0
ok()   { PASA=$((PASA + 1)); printf '  ✓ %s\n' "$1"; }
mal()  { FALLA=$((FALLA + 1)); printf '  ✘ %s\n     %s\n' "$1" "${2:-}"; }
caso() { printf '\n▸ %s\n' "$1"; }

# Corre el script y deja SALIDA y CODIGO. Vacía antes el registro de llamadas.
correr() {
  : > "$LLAMADAS"
  SALIDA="$(cd "$REPO" && bash "$PR" "$@" 2>&1)"; CODIGO=$?
}
cuantas() { grep -c "^$1" "$LLAMADAS" 2>/dev/null || true; }

echo "════════════════════════════════════════════════════════════"
echo " Banco de pruebas-rapidas.sh — compilar una vez, probar muchas"
echo "════════════════════════════════════════════════════════════"

# ─────────────────────────────────────────────────────────────────
caso "compilar · build-for-testing por id, -jobs 2 y derived data propio"
correr compilar --sim "$UDID"
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió $CODIGO" "$SALIDA"
[ "$(cuantas build-for-testing)" = 1 ] && ok "un build-for-testing" || mal "build-for-testing: $(cuantas build-for-testing)" "$(cat "$LLAMADAS")"
grep -q "platform=iOS Simulator,id=$UDID" "$LLAMADAS" && ok "destino por id" || mal "el destino no lleva el id" "$(cat "$LLAMADAS")"
grep -q -- "-jobs 2" "$LLAMADAS" && ok "-jobs 2" || mal "falta -jobs 2" "$(cat "$LLAMADAS")"
grep -q -- "-derivedDataPath $REPO/.deriveddata/pruebas-rapidas" "$LLAMADAS" && ok "derived data del árbol" || mal "derived data inesperado" "$(cat "$LLAMADAS")"
grep -q -- "-only-testing" "$LLAMADAS" && mal "compiló filtrado sin --solo-unitarias" "$(cat "$LLAMADAS")" || ok "sin filtro: compila también YalaUITests"

# ─────────────────────────────────────────────────────────────────
caso "probar con la huella igual · reusa, no recompila"
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió $CODIGO" "$SALIDA"
[ "$(cuantas build-for-testing)" = 0 ] && ok "no recompila" || mal "recompiló con la huella igual" "$(cat "$LLAMADAS")"
[ "$(cuantas test-without-building)" = 1 ] && ok "un test-without-building" || mal "test-without-building: $(cuantas test-without-building)" "$(cat "$LLAMADAS")"
grep -q -- "-xctestrun .*\.xctestrun" "$LLAMADAS" && ok "corre con el .xctestrun guardado" || mal "no pasa -xctestrun" "$(cat "$LLAMADAS")"
grep -q -- "$FILTRO" "$LLAMADAS" && ok "pasa el filtro" || mal "no pasa el filtro" "$(cat "$LLAMADAS")"
echo "$SALIDA" | grep -q "reusada" && ok "dice que reusó" || mal "no dice que reusó" "$SALIDA"
echo "$SALIDA" | grep -q "Casos: *3" && ok "cuenta 3 casos" || mal "no cuenta los casos" "$SALIDA"
grep -q "simctl boot $UDID" "$LLAMADAS" && ok "enciende el simulador apagado para probar" || mal "no encendió el simulador" "$(cat "$LLAMADAS")"

# ─────────────────────────────────────────────────────────────────
caso "un cambio en docs/ · no recompila"
echo cambio >> "$REPO/docs/nota.txt"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "no recompila por docs/" || mal "recompiló por un cambio en docs/" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "cambia un .swift · recompila antes de probar y lo dice"
echo 'let b = 2' >> "$REPO/Yala/A.swift"
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió $CODIGO" "$SALIDA"
[ "$(cuantas build-for-testing)" = 1 ] && ok "recompila" || mal "no recompiló con un .swift cambiado" "$(cat "$LLAMADAS")"
[ "$(cuantas test-without-building)" = 1 ] && ok "y luego corre" || mal "no corrió tras recompilar" "$(cat "$LLAMADAS")"
echo "$SALIDA" | grep -q "Recompilo" && ok "lo dice en una línea" || mal "no avisa de la recompilación" "$SALIDA"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "la siguiente vuelve a reusar" || mal "recompiló otra vez sin cambios" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "aparece un .swift nuevo sin trackear · recompila"
echo 'let c = 3' > "$REPO/Yala/Nuevo.swift"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 1 ] && ok "recompila" || mal "no vio el fichero nuevo" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "cambia el HEAD sin cambiar el contenido · recompila"
(cd "$REPO" && git add -A && git commit -qm nuevo)
correr probar "$FILTRO" --sim "$UDID"
# Árbol limpio antes y después: lo único que cambia es el HEAD.
(cd "$REPO" && git commit -q --allow-empty -m vacio)
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 1 ] && ok "recompila (las pruebas de cableado leen el árbol)" || mal "reusó un binario de otro HEAD" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "el build falla · no corre el binario anterior"
echo 'let d = b' >> "$REPO/Yala/A.swift"
export FALSO_BUILD_FALLA=1
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 4 ] && ok "sale 4" || mal "salió $CODIGO, esperaba 4" "$SALIDA"
[ "$(cuantas test-without-building)" = 0 ] && ok "no corre nada" || mal "corrió el binario viejo con el build roto" "$(cat "$LLAMADAS")"
echo "$SALIDA" | grep -q "error:" && ok "enseña el error del build" || mal "no enseña el error" "$SALIDA"
# Y la huella anterior no resucita: deshacer el cambio no debe reusar el binario viejo, porque
# el build fallido pudo dejar productos a medias.
(cd "$REPO" && git checkout -q -- Yala/A.swift)
unset FALSO_BUILD_FALLA
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 1 ] && ok "tras un build fallido, la siguiente recompila" || mal "reusó tras un build fallido" "$SALIDA"
export FALSO_BUILD_FALLA=1
correr compilar --sim "$UDID"
[ "$CODIGO" -eq 4 ] && ok "compilar con build roto sale 4" || mal "compilar salió $CODIGO" "$SALIDA"
unset FALSO_BUILD_FALLA

# ─────────────────────────────────────────────────────────────────
caso "destino genérico · rechazado sin llamar a xcodebuild"
correr compilar --sim "generic/platform=iOS Simulator"
{ [ "$CODIGO" -eq 2 ] && [ "$(cuantas build-for-testing)" = 0 ] && echo "$SALIDA" | grep -q "genérico"; } && ok "--sim genérico, y dice por qué" || mal "--sim genérico salió $CODIGO" "$SALIDA$(cat "$LLAMADAS")"
correr compilar --destino "generic/platform=iOS Simulator"
{ [ "$CODIGO" -eq 2 ] && [ "$(cuantas build-for-testing)" = 0 ] && echo "$SALIDA" | grep -q "genérico"; } && ok "--destino genérico, y dice por qué" || mal "--destino genérico salió $CODIGO" "$SALIDA$(cat "$LLAMADAS")"
correr probar "$FILTRO" -destination "generic/platform=iOS Simulator" --sim "$UDID"
{ [ "$CODIGO" -eq 2 ] && [ "$(cuantas build-for-testing)" = 0 ] && [ "$(cuantas test-without-building)" = 0 ]; } && ok "-destination en los filtros" || mal "-destination genérico salió $CODIGO" "$SALIDA"
correr compilar --destino "platform=iOS Simulator,id=$UDID"
[ "$CODIGO" -eq 0 ] && ok "--destino por id sí vale" || mal "--destino por id salió $CODIGO" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "--solo-unitarias · filtra el build; un filtro de UI lo amplía"
correr compilar --solo-unitarias --sim "$UDID"
grep -q -- "build-for-testing.*-only-testing:YalaTests" "$LLAMADAS" && ok "build con -only-testing:YalaTests" || mal "el build no va filtrado" "$(cat "$LLAMADAS")"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "una unitaria reusa" || mal "recompiló para una unitaria" "$SALIDA"
correr probar "-only-testing:YalaUITests/MiPantallaUITests" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 1 ] && ok "una de interfaz recompila" || mal "corrió UI sobre un build sin YalaUITests" "$(cat "$LLAMADAS")"
grep "^build-for-testing" "$LLAMADAS" | grep -q -- "-only-testing" && mal "la recompilación sigue filtrada" "$(cat "$LLAMADAS")" || ok "y compila con todo"

# ─────────────────────────────────────────────────────────────────
caso "clasificación de la corrida por exit code"
export FALSO_CERO=1
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 3 ] && ok "«Executed 0 tests» con exit 0 → 3" || mal "cero casos salió $CODIGO" "$SALIDA"
unset FALSO_CERO
export FALSO_TEST_FALLA=1
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 65 ] && ok "línea de fallo → 65" || mal "fallo de test salió $CODIGO" "$SALIDA"
unset FALSO_TEST_FALLA
export FALSO_INFRA=1
correr probar "$FILTRO" --sim "$UDID"
[ "$CODIGO" -eq 70 ] && ok "65 sin línea de fallo → 70 (infraestructura)" || mal "infraestructura salió $CODIGO" "$SALIDA"
unset FALSO_INFRA

# ─────────────────────────────────────────────────────────────────
caso "probar sin filtros · rechazado (la suite completa no va por aquí)"
correr probar --sim "$UDID"
[ "$CODIGO" -eq 2 ] && ok "sale 2" || mal "salió $CODIGO" "$SALIDA"

# ─────────────────────────────────────────────────────────────────
caso "pipeline serial · apaga el simulador para compilar solo si nadie tiene el turno"
echo Booted > "$ESTADO_SIM"
correr compilar --sim "$UDID"
grep -q "simctl shutdown $UDID" "$LLAMADAS" && ok "turno libre: lo apaga" || mal "no lo apagó con el turno libre" "$(cat "$LLAMADAS")"
echo Booted > "$ESTADO_SIM"
bash "$REPO/qa/scripts/sim-lock.sh" --quiet -- sleep 6 &
OTRO=$!
sleep 1.5
correr compilar --sim "$UDID"
grep -q "simctl shutdown" "$LLAMADAS" && mal "apagó el simulador con el turno de otra sesión" "$(cat "$LLAMADAS")" || ok "turno ajeno: no lo toca"
[ "$CODIGO" -eq 0 ] && ok "y compila igual" || mal "no compiló con el turno ajeno" "$SALIDA"
kill "$OTRO" 2>/dev/null; wait "$OTRO" 2>/dev/null

# ─────────────────────────────────────────────────────────────────
caso "módulo de pruebas vacío por defecto · el build va por el espejo del compilador"
ESPEJO="$REPO/.deriveddata/pruebas-rapidas/pruebas-rapidas/toolchain-espejo/usr/bin/swift-frontend"
MODULO="$REPO/.deriveddata/pruebas-rapidas/Build/Intermediates.noindex/Yala.build/Debug-iphonesimulator/YalaTests.build/Objects-normal/arm64/YalaTests.swiftmodule"
correr compilar --sim "$UDID"
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió $CODIGO" "$SALIDA"
grep "^build-for-testing" "$LLAMADAS" | grep -q "FRONTEND=$ESPEJO\$" && ok "build con SWIFT_DRIVER_SWIFT_FRONTEND_EXEC al espejo" || mal "el build no va por el espejo" "$(cat "$LLAMADAS")"
echo "$SALIDA" | grep -q "módulo de pruebas vacío" && ok "lo dice" || mal "no dice que el módulo va vacío" "$SALIDA"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "probar reusa" || mal "recompiló sin cambios" "$SALIDA"
grep "^test-without-building" "$LLAMADAS" | grep -q "FRONTEND=\$" && ok "la corrida no lleva el envoltorio" || mal "test-without-building lleva el envoltorio" "$(cat "$LLAMADAS")"

caso "--con-modulo · compila con el módulo entero y borra el vacío guardado"
echo vacio > "$MODULO"
correr probar "$FILTRO" --con-modulo --sim "$UDID"
[ "$(cuantas build-for-testing)" = 1 ] && ok "probar --con-modulo sobre un build vacío recompila" || mal "reusó el build con el módulo vacío" "$SALIDA"
echo "$SALIDA" | grep -q "con-modulo" && ok "y dice por qué" || mal "no dice por qué recompila" "$SALIDA"
grep "^build-for-testing" "$LLAMADAS" | grep -q "FRONTEND=\$" && ok "sin envoltorio" || mal "--con-modulo siguió usando el espejo" "$(cat "$LLAMADAS")"
[ "$(cat "$MODULO" 2>/dev/null)" = modulo ] && ok "el módulo vacío guardado se borró antes del build" || mal "el módulo vacío sobrevivió" "$(cat "$MODULO" 2>/dev/null)"
correr probar "$FILTRO" --con-modulo --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "con el entero ya guardado, reusa" || mal "recompiló con el entero guardado" "$SALIDA"
correr probar "$FILTRO" --sim "$UDID"
[ "$(cuantas build-for-testing)" = 0 ] && ok "sin --con-modulo también reusa el entero" || mal "recompiló solo para vaciar el módulo" "$SALIDA"
echo otro > "$MODULO"
correr compilar --con-modulo --sim "$UDID"
[ "$(cat "$MODULO" 2>/dev/null)" = otro ] && ok "de entero a entero no borra nada" || mal "borró el módulo con el entero ya guardado" "$(cat "$MODULO" 2>/dev/null)"

caso "el espejo no se monta · compila con el módulo entero y lo dice"
export FALSO_ESPEJO_FALLA=1
correr compilar --sim "$UDID"
[ "$CODIGO" -eq 0 ] && ok "sale 0" || mal "salió $CODIGO" "$SALIDA"
grep "^build-for-testing" "$LLAMADAS" | grep -q "FRONTEND=\$" && ok "sin envoltorio" || mal "pasó un envoltorio roto" "$(cat "$LLAMADAS")"
echo "$SALIDA" | grep -q "No pude montar el espejo" && ok "lo dice" || mal "no avisa" "$SALIDA"
unset FALSO_ESPEJO_FALLA

echo
echo "────────────────────────────────────────────────────────────"
echo " $PASA pasan · $FALLA fallan"
echo "────────────────────────────────────────────────────────────"
[ "$FALLA" -eq 0 ]
