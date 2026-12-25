#!/usr/bin/env bash
# Banco de `ci-simulador-fondo.sh`. No toca ningún simulador: un `ci-simulador.sh` y un `xcrun` de
# mentira en un temporal.
#
#   bash qa/scripts/ci-simulador-fondo-test.sh
#
# Lo que tiene que cumplir:
#   1. `lanzar` vuelve enseguida; `esperar` deja `udid` y `runtime` en el GITHUB_OUTPUT del paso.
#   2. Con `--arrancar`, arranca el device que eligió `ci-simulador.sh` (boot + bootstatus).
#   3. Si el arranque falla, avisa y sale en verde: lo arrancará el primer test.
#   4. Si `ci-simulador.sh` sale en rojo, `esperar` sale con su código y no lo arranca.
#   5. `esperar` sin `lanzar` → 1. Una preparación que pasa del tope → 1.
#   6. Las anotaciones de `ci-simulador.sh` salen en el paso de `esperar`.
#   7. Con SIM_ALIGERAR=1 deja la lista de servicios apagados ANTES de arrancar, también en `otro`; sin ella no
#      la escribe; si no puede escribirla, avisa y sigue en verde.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$AQUI/ci-simulador-fondo.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export SIM_FONDO_DIR="$T/estado" CI_SIMULADOR="$T/ci-simulador.sh" PATH="$T/bin:$PATH"
mkdir -p "$T/bin"

fallos=0
ok()  { echo "  ok  $1"; }
mal() { echo "  MAL $1"; fallos=$((fallos + 1)); }

# ci-simulador.sh de mentira: MODO_SIM=verde|rojo|lento
cat > "$CI_SIMULADOR" <<'FAKE'
#!/bin/bash
case "${MODO_SIM:-verde}" in
  rojo)  echo "::error title=Simulador::no hay runtime"; exit 1 ;;
  lento) sleep 30 ;;
esac
echo "::warning title=Runtime::aviso de prueba"
echo "udid=AAAA-1111" >> "$GITHUB_OUTPUT"
echo "runtime=iOS 27.0 (24A0)" >> "$GITHUB_OUTPUT"
echo "runtime_id=RT-${SIM_EXCLUIR:+otro}" >> "$GITHUB_OUTPUT"
[ -z "${SIM_EXCLUIR:-}" ] || { echo "excluye:$SIM_EXCLUIR"; echo "udid=BBBB-2222" >> "$GITHUB_OUTPUT"; }
echo "**Entorno de test:** de prueba" >> "$GITHUB_STEP_SUMMARY"
FAKE
# xcrun de mentira: apunta lo que le piden; FALLA_BOOT=si hace fallar el boot.
cat > "$T/bin/xcrun" <<FAKE
#!/bin/bash
echo "\$*" >> "$T/xcrun.log"
[ "\$2" = boot ] && [ "\${FALLA_BOOT:-no}" = si ] && exit 149
exit 0
FAKE
chmod +x "$CI_SIMULADOR" "$T/bin/xcrun"

paso() {  # corre `esperar` con salidas del paso en ficheros nuevos
  : > "$T/out"; : > "$T/sum"
  GITHUB_OUTPUT="$T/out" GITHUB_STEP_SUMMARY="$T/sum" bash "$SCRIPT" esperar "$@" > "$T/log" 2>&1
}

echo "1. verde sin arrancar"
rm -f "$T/xcrun.log"
t0=$(date +%s); bash "$SCRIPT" lanzar > /dev/null 2>&1; dt=$(( $(date +%s) - t0 ))
[ "$dt" -lt 2 ] && ok "lanzar vuelve enseguida" || mal "lanzar tardó $dt s"
paso; rc=$?
[ "$rc" = 0 ] && ok "esperar sale 0" || mal "esperar salió $rc: $(cat "$T/log")"
grep -qx "udid=AAAA-1111" "$T/out" && grep -q "^runtime=" "$T/out" && ok "copia udid y runtime" || mal "salidas: $(cat "$T/out")"
grep -q "Entorno de test" "$T/sum" && ok "copia el resumen" || mal "sin resumen"
grep -q "::warning title=Runtime" "$T/log" && ok "las anotaciones salen en el paso" || mal "anotación perdida"
[ ! -f "$T/xcrun.log" ] && ok "sin --arrancar no arranca nada" || mal "arrancó sin pedirlo"

echo "2. verde con --arrancar"
rm -f "$T/xcrun.log"
bash "$SCRIPT" lanzar --arrancar > /dev/null 2>&1; paso; rc=$?
[ "$rc" = 0 ] && ok "esperar sale 0" || mal "esperar salió $rc"
grep -qx "simctl boot AAAA-1111" "$T/xcrun.log" && grep -qx "simctl bootstatus AAAA-1111" "$T/xcrun.log" \
  && ok "arranca el device elegido" || mal "xcrun recibió: $(cat "$T/xcrun.log" 2>/dev/null)"

echo "3. arranque fallido"
FALLA_BOOT=si bash "$SCRIPT" lanzar --arrancar > /dev/null 2>&1; paso; rc=$?
[ "$rc" = 0 ] && ok "sigue en verde" || mal "salió $rc"
grep -q "Simulador sin arrancar" "$T/log" && ok "lo avisa" || mal "no avisa"

echo "4. ci-simulador.sh en rojo"
rm -f "$T/xcrun.log"
MODO_SIM=rojo bash "$SCRIPT" lanzar --arrancar > /dev/null 2>&1; paso; rc=$?
[ "$rc" = 1 ] && ok "esperar sale 1" || mal "esperar salió $rc"
[ ! -f "$T/xcrun.log" ] && ok "no intenta arrancar" || mal "intentó arrancar"
[ ! -s "$T/out" ] && ok "sin udid" || mal "dejó salidas: $(cat "$T/out")"

echo "5. sin lanzar y tope"
rm -rf "$SIM_FONDO_DIR"; paso; rc=$?
[ "$rc" = 1 ] && ok "esperar sin lanzar sale 1" || mal "salió $rc"
MODO_SIM=lento bash "$SCRIPT" lanzar > /dev/null 2>&1
t0=$(date +%s); paso --tope 2; rc=$?; dt=$(( $(date +%s) - t0 ))
[ "$rc" = 1 ] && [ "$dt" -lt 10 ] && ok "pasar del tope sale 1 a tiempo ($dt s)" || mal "tope: rc $rc, $dt s"
grep -q "pasó del tope" "$T/log" && ok "dice que fue el tope" || mal "no dice el tope"

echo "6. otro: cambia de runtime tras un corte (2026-12-17)"
rm -rf "$SIM_FONDO_DIR"; bash "$SCRIPT" otro > "$T/log" 2>&1; rc=$?
[ "$rc" = 1 ] && ok "sin simulador previo sale 1" || mal "salió $rc"
bash "$SCRIPT" lanzar --arrancar > /dev/null 2>&1; paso; rm -f "$T/xcrun.log"
[ "$(bash "$SCRIPT" udid)" = AAAA-1111 ] && ok "udid da el de ahora" || mal "udid: $(bash "$SCRIPT" udid)"
bash "$SCRIPT" otro > "$T/log" 2>&1; rc=$?
[ "$rc" = 0 ] && [ "$(tail -1 "$T/log")" = "udid=BBBB-2222" ] && ok "la última línea es el nuevo udid" || mal "rc $rc: $(cat "$T/log")"
grep -q "excluye:.*RT-" "$T/log" && ok "excluye el runtime que había" || mal "no lo excluyó: $(cat "$T/log")"
grep -qx "simctl shutdown AAAA-1111" "$T/xcrun.log" && grep -qx "simctl boot BBBB-2222" "$T/xcrun.log" \
  && ok "apaga el viejo y arranca el nuevo" || mal "xcrun recibió: $(cat "$T/xcrun.log")"
[ "$(bash "$SCRIPT" udid)" = BBBB-2222 ] && ok "udid da el nuevo" || mal "udid: $(bash "$SCRIPT" udid)"
MODO_SIM=rojo bash "$SCRIPT" otro > "$T/log" 2>&1; rc=$?
[ "$rc" = 0 ] && ! grep -q '^udid=' "$T/log" && grep -q "no hay otro runtime" "$T/log" \
  && ok "sin otro runtime reinicia el mismo y lo dice" || mal "rc $rc: $(cat "$T/log")"
grep -q "excluye:" "$T/log" && mal "no debía elegir" || ok "no inventa un udid"

echo "7. aligerar (YAL-738)"
export SIM_VAR_TMP="$T/var"
lista() { echo "$SIM_VAR_TMP/com.apple.CoreSimulator.SimDevice.$1/disabled.plist"; }
rm -rf "$SIM_FONDO_DIR"; bash "$SCRIPT" lanzar > /dev/null 2>&1; paso
[ ! -e "$SIM_VAR_TMP" ] && ok "sin SIM_ALIGERAR no apaga nada" || mal "escribió sin que se lo pidieran"
rm -f "$T/xcrun.log"; SIM_ALIGERAR=1 bash "$SCRIPT" lanzar > /dev/null 2>&1; paso; rc=$?
[ "$rc" = 0 ] && grep -q "servicios apagados en AAAA-1111" "$T/log" && ok "lo dice en el paso" || mal "rc $rc: $(cat "$T/log")"
plutil -lint -s "$(lista AAAA-1111)" 2>/dev/null || python3 -c 'import plistlib,sys; plistlib.load(open(sys.argv[1],"rb"))' "$(lista AAAA-1111)" \
  && ok "la lista es un plist válido" || mal "plist roto"
[ "$(python3 -c 'import plistlib,sys; d=plistlib.load(open(sys.argv[1],"rb")); print(len(d)>100 and all(v is True for v in d.values()))' "$(lista AAAA-1111)")" = True ] \
  && ok "más de 100, todos apagados" || mal "lista corta o con valores raros"
# Los tres que cuelgan o ponen a girar el simulador, y los que las pruebas usan.
for s in nanoregistryd sleepd PosterBoard storekitd securityd usernotificationsd cloudd searchd cfprefsd.xpc.daemon testmanagerd; do
  grep -q "<key>com.apple.$s</key>" "$(lista AAAA-1111)" && mal "apaga $s" || ok "deja $s"
done
SIM_ALIGERAR=1 bash "$SCRIPT" otro > "$T/log" 2>&1
[ -f "$(lista BBBB-2222)" ] && [ "$(tail -1 "$T/log")" = "udid=BBBB-2222" ] && ok "otro también aligera, y la última línea sigue siendo el udid" || mal "otro: $(cat "$T/log")"
: > "$T/no-es-carpeta"
SIM_VAR_TMP="$T/no-es-carpeta" SIM_ALIGERAR=1 bash "$SCRIPT" lanzar > /dev/null 2>&1; paso; rc=$?
[ "$rc" = 0 ] && grep -q "Simulador sin aligerar" "$T/log" && ok "si no puede, avisa y sigue" || mal "rc $rc: $(cat "$T/log")"

echo
if [ "$fallos" -eq 0 ]; then echo "ci-simulador-fondo: todo en orden"; else echo "ci-simulador-fondo: $fallos caso(s) MAL"; exit 1; fi
