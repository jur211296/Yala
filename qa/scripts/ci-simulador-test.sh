#!/usr/bin/env bash
# Banco de qa/scripts/ci-simulador.sh. No toca ningún simulador: sustituye `xcrun` y
# `killall` por falsos que leen el escenario de un directorio temporal.
#
#   bash qa/scripts/ci-simulador-test.sh
#
# El script corre con el bash 3.2 del sistema y `LC_ALL=en_US.UTF-8`, como en el runner. Ahí `"$VAR»"`
# lee los bytes de «»» como parte del nombre y `set -u` revienta (run 43856642912); con el locale C
# de una sesión local no se ve.
#
# El `xcodebuild` falso también contesta `-showdestinations` (casos 18-22): por defecto ve todos los
# devices del escenario, y `NO_VE` le quita los UDID que la imagen de turno no ofrece como destino.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$AQUI/ci-simulador.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# xcrun falso. Cada llamada a `simctl list -j` consume el siguiente fichero `lista.N`;
# cuando se acaban, repite el último. `create` deja constancia y devuelve `CREADO-<runtime>`;
# si el runtime está en `incompatibles`, contesta como el runner del 2026-10-23 (403,
# «Incompatible device»), y si existe `falla-una`, falla una vez con otro error.
cat > "$T/xcrun" <<'FAKE'
#!/usr/bin/env bash
D="$ESCENARIO"
case "$*" in
  "--sdk iphonesimulator --show-sdk-version") cat "$D/sdk" ;;
  "simctl list -j")
    n=$(cat "$D/n" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$D/n"
    f="$D/lista.$n"; [ -f "$f" ] || f="$(ls "$D"/lista.* | sort -t. -k2 -n | tail -1)"
    cat "$f" ;;
  simctl\ create*)
    echo "$*" >> "$D/creados"; rt="${@: -1}"
    if grep -qx "$rt" "$D/incompatibles" 2>/dev/null; then
      echo "An error was encountered processing the command (domain=com.apple.CoreSimulator.SimError, code=403):" >&2
      echo "Incompatible device" >&2; exit 1
    fi
    if [ -f "$D/falla-una" ]; then rm -f "$D/falla-una"; echo "Unable to boot CoreSimulator" >&2; exit 1; fi
    echo "CREADO-${rt##*.}" ;;
  "simctl list runtimes") echo "(sin runtimes)" ;;
  "simctl list devices") echo "lista de devices" ;;
  *) echo "xcrun falso: llamada inesperada: $*" >&2; exit 9 ;;
esac
FAKE
cat > "$T/killall" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >> "$ESCENARIO/reinicios"
FAKE
cat > "$T/xcodebuild" <<'FAKE'
#!/usr/bin/env bash
D="$ESCENARIO"
# `-version` es el preflight, no una descarga.
if [ "$*" = "-version" ]; then printf 'Xcode 27.1\nBuild version 27A9275\n'; exit 0; fi
# `-showdestinations`: por defecto ve todo device del escenario (los de las listas y los creados),
# salvo los UDID de `no-ve`. Con `destinos-falla`, contesta con error, como un xcodebuild roto.
if [ "${1:-}" = "-showdestinations" ]; then
  echo "$*" >> "$D/validaciones"
  if [ -f "$D/destinos-falla" ]; then echo "xcodebuild: error: no se pudo abrir el proyecto" >&2; exit 74; fi
  echo 'Available destinations for the "Yala Dev" scheme:'
  echo '		{ platform:iOS Simulator, id:dvtdevice-DVTiOSDeviceSimulatorPlaceholder-iphonesimulator:placeholder, name:Any iOS Simulator Device }'
  { cat "$D"/lista.* | grep -o '"udid":"[^"]*"' | cut -d'"' -f4; sed 's/.* com.apple.CoreSimulator.SimRuntime./CREADO-/' "$D/creados"; } |
    sort -u | while read -r u; do
      grep -qx "$u" "$D/no-ve" 2>/dev/null || echo "		{ platform:iOS Simulator, arch:arm64, id:$u, OS:27.x, name:iPhone 17 Pro }"
    done
  echo '		{ platform:iOS Simulator, arch:arm64, id:VISIBLE-272, OS:27.2, name:iPhone 17 }'
  echo
  echo 'Ineligible destinations for the "Yala Dev" scheme:'
  echo "		{ platform:iOS Simulator, id:$(cat "$D/no-ve" 2>/dev/null | head -1), name:iPhone 17 Pro, error:no se ve }"
  exit 0
fi
echo "$*" >> "$D/descargas"
FAKE
chmod +x "$T/xcrun" "$T/killall" "$T/xcodebuild"

RT26_5='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-26-5","version":"26.5","platform":"iOS","isAvailable":true}'
RT26_4='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-26-4","version":"26.4","platform":"iOS","isAvailable":true}'
RT27_0='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-0","version":"27.0","platform":"iOS","isAvailable":true}'
# Los dos runtimes de la imagen xcode-27-arm64 20261022.0305, con su `supportedDeviceTypes`:
# el 27.1 (24A94425) solo trae el iPhone Duo; el 27.0 admite el iPhone 17 Pro.
TIPO='{"identifier":"com.apple.CoreSimulator.SimDeviceType.'
RT27_1_DUO='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-1","version":"27.1","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-Duo"}]}'
RT27_0_17PRO='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-0","version":"27.0","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-17"},'"$TIPO"'iPhone-17-Pro"}]}'
# El mismo 27.1 sin la clave: solo el 403 de `create` delata que no admite el modelo.
RT27_1='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-1","version":"27.1","platform":"iOS","isAvailable":true}'
# Los cuatro de la imagen 20261104.0337.1 (Xcode 27.2 final): vuelve el 27.0 y llega un 27.2 que SÍ
# admite el iPhone 17 Pro, más un 27.2 solo del Duo. Con el SDK 27.1, el 27.2 es más nuevo.
RT27_0_B='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-0","version":"27.0","buildversion":"24A335","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-17-Pro"}]}'
RT27_2_17PRO='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-2","version":"27.2","buildversion":"24B8117","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-17"},'"$TIPO"'iPhone-17-Pro"}]}'
RT27_2_DUO='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4","version":"27.2","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-Duo"}]}'
RT27_3_17PRO='{"identifier":"com.apple.CoreSimulator.SimRuntime.iOS-27-3","version":"27.3","platform":"iOS","isAvailable":true,"supportedDeviceTypes":['"$TIPO"'iPhone-17-Pro"}]}'
dev() { echo "{\"name\":\"$1\",\"udid\":\"$2\",\"isAvailable\":${3:-true}}"; }
VACIO='{"devicetypes":[],"runtimes":[],"devices":{}}'

fallos=0
# caso <nombre> <sdk> <exit> <udid|-> <reinicios> <creados> <descargas> lista...
caso() {
  local nombre="$1" sdk="$2" exit_esp="$3" udid_esp="$4" rein_esp="$5" crea_esp="$6" desc_esp="$7"; shift 7
  local d="$T/$nombre"; mkdir -p "$d"; echo "$sdk" > "$d/sdk"
  local i=0; for l in "$@"; do i=$((i+1)); echo "$l" > "$d/lista.$i"; done
  : > "$d/out"; : > "$d/reinicios"; : > "$d/creados"; : > "$d/descargas"
  printf '%s\n' ${INCOMPATIBLES:-} > "$d/incompatibles"; [ -z "${FALLA_UNA:-}" ] || : > "$d/falla-una"
  printf '%s\n' ${NO_VE:-} > "$d/no-ve"; [ -z "${DESTINOS_FALLA:-}" ] || : > "$d/destinos-falla"
  ESCENARIO="$d" XCRUN="$T/xcrun" KILLALL="$T/killall" XCODEBUILD="$T/xcodebuild" GITHUB_OUTPUT="$d/out" \
    SIM_INTENTOS=4 SIM_DESCARGA_TRAS=2 SIM_ESPERA=0 SIM_HASTA_SDK="${HASTA_SDK:-no}" \
    ImageVersion="${IMAGEN:-}" SIM_EXCLUIR="${EXCLUIR:-}" SIM_PROJECT="$T" SIM_DERIVED="$d/ddp" LC_ALL=en_US.UTF-8 /bin/bash "$SCRIPT" > "$d/log" 2>&1
  local ex=$? udid; udid="$(sed -n 's/^udid=//p' "$d/out")"; [ -n "$udid" ] || udid="-"
  local rein crea; rein=$(wc -l < "$d/reinicios" 2>/dev/null || echo 0); rein=$((rein+0))
  crea=$(wc -l < "$d/creados" 2>/dev/null || echo 0); crea=$((crea+0)); local desc; desc=$(wc -l < "$d/descargas"); desc=$((desc+0))
  local extra=ok
  # LOG_TIENE: texto que el log tiene que traer (el preflight, un aviso…).
  if [ -n "${LOG_TIENE:-}" ] && ! grep -qF -- "$LOG_TIENE" "$d/log"; then extra="falta en el log «${LOG_TIENE}»"; fi
  # SALIDA_TIENE: línea que $GITHUB_OUTPUT tiene que traer.
  if [ -n "${SALIDA_TIENE:-}" ] && ! grep -qxF -- "$SALIDA_TIENE" "$d/out"; then extra="falta en la salida «${SALIDA_TIENE}»"; fi
  if [ "$extra" = ok ] && [ "$ex" = "$exit_esp" ] && [ "$udid" = "$udid_esp" ] && [ "$rein" = "$rein_esp" ] && [ "$crea" = "$crea_esp" ] && [ "$desc" = "$desc_esp" ]; then
    echo "ok   $nombre"
  else
    echo "FALLA $nombre: exit $ex/$exit_esp udid $udid/$udid_esp reinicios $rein/$rein_esp creados $crea/$crea_esp descargas $desc/$desc_esp ($extra)"
    sed 's/^/      /' "$d/log"; fallos=$((fallos+1))
  fi
}

# 1. El caso de siempre: el device está y casa con el SDK.
caso encontrado 26.5 0 AAA 0 0 0 \
  "{\"runtimes\":[$RT26_5],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-26-5\":[$(dev 'iPhone 17 Pro' AAA)]}}"
# 2. El nombre en dos runtimes: gana el del SDK aunque haya uno más nuevo.
caso gana-el-del-sdk 26.5 0 SDK 0 0 0 \
  "{\"runtimes\":[$RT27_0,$RT26_5],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-27-0\":[$(dev 'iPhone 17 Pro' NUEVO)],\"com.apple.CoreSimulator.SimRuntime.iOS-26-5\":[$(dev 'iPhone 17 Pro' SDK)]}}"
# 3. Ningún runtime casa con el SDK: el más nuevo de los que NO pasan del SDK, aunque haya uno más
#    nuevo con el device ya creado (hasta el 2026-11-07 ganaba el más nuevo: ver caso 13).
caso sin-sdk-el-que-no-pasa 26.5 0 VIEJO 0 0 0 \
  "{\"runtimes\":[$RT26_4,$RT27_0],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-26-4\":[$(dev 'iPhone 17 Pro' VIEJO)],\"com.apple.CoreSimulator.SimRuntime.iOS-27-0\":[$(dev 'iPhone 17 Pro' NUEVO)]}}"
# 4. Hay runtime pero no device (o solo uno no disponible, u otro modelo): se crea.
caso crea-por-tipo 26.5 0 CREADO-iOS-26-5 0 1 0 \
  "{\"runtimes\":[$RT26_5],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-26-5\":[$(dev 'iPhone 17 Pro' ROTO false),$(dev 'iPhone 17' OTRO)]}}"
# 5. La caída real: CoreSimulator vacío dos veces y luego responde. Dos reinicios, y
#    a la segunda vacía (SIM_DESCARGA_TRAS=2) descarga la plataforma una vez.
caso vacio-y-se-recupera 26.5 0 TARDE 2 0 1 \
  "$VACIO" "$VACIO" \
  "{\"runtimes\":[$RT26_5],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-26-5\":[$(dev 'iPhone 17 Pro' TARDE)]}}"
# 6. Nunca responde: falla con exit 1, sin udid, no reinicia tras la última vuelta y
#    descarga UNA sola vez aunque sigan llegando vueltas vacías.
caso vacio-siempre 26.5 1 - 3 0 1 "$VACIO"
# 8. Un solo vacío y luego responde: no llega al umbral, no descarga.
caso un-vacio-no-descarga 26.5 0 PRONTO 1 0 0 \
  "$VACIO" \
  "{\"runtimes\":[$RT26_5],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-26-5\":[$(dev 'iPhone 17 Pro' PRONTO)]}}"
# 7. Salida rota de simctl (no JSON): cuenta como vacío, no revienta el script.
caso json-roto 26.5 1 - 3 0 1 "esto no es json"
# 9. La caída del 2026-10-23: el runtime que casa con el SDK (27.1) solo admite el iPhone
#    Duo. Se descarta por `supportedDeviceTypes` y se crea en el 27.0, a la primera.
caso sdk-solo-duo-se-descarta 27.1 0 CREADO-iOS-27-0 0 1 0 \
  "{\"runtimes\":[$RT27_1_DUO,$RT27_0_17PRO],\"devices\":{}}"
# 10. Mismo runtime sin `supportedDeviceTypes`: el `create` en 27.1 da 403 «Incompatible
#     device», se excluye y la vuelta siguiente crea en el 27.0, sin reiniciar CoreSimulator.
INCOMPATIBLES=com.apple.CoreSimulator.SimRuntime.iOS-27-1 \
caso incompatible-se-excluye 27.1 0 CREADO-iOS-27-0 0 2 0 \
  "{\"runtimes\":[$RT27_1,$RT27_0],\"devices\":{}}"
# 11. Solo hay el runtime del Duo: cuenta como vacía (reinicia y descarga una vez) y falla
#     con exit 1 sin intentar un `create` que no puede salir.
caso solo-runtime-incompatible 27.1 1 - 3 0 1 \
  "{\"runtimes\":[$RT27_1_DUO],\"devices\":{}}"
# 12. Otro fallo de `create` no excluye el runtime: se reinicia y se reintenta en el mismo.
FALLA_UNA=si \
caso otro-fallo-reintenta-mismo 26.5 0 CREADO-iOS-26-5 1 2 0 \
  "{\"runtimes\":[$RT26_5],\"devices\":{}}"

# 13. La caída del 2026-11-05 (imagen 20261104.0337.1, runs 42064641786 a 42383702440): SDK 27.1,
#     el 27.1 solo del Duo, y un 27.2 que SÍ admite el iPhone 17 Pro. Antes ganaba el 27.2 y el
#     paquete de UI no cargaba en ninguna tanda. Ahora se crea en el 27.0, y el preflight lo dice.
LOG_TIENE="runtime iOS 27.0 (24A335, com.apple.CoreSimulator.SimRuntime.iOS-27-0) · anterior al SDK 27.1 (compatible)" \
SALIDA_TIENE="runtime=iOS 27.0 (24A335)" \
caso imagen-1104-gana-el-27-0 27.1 0 CREADO-iOS-27-0 0 1 0 \
  "{\"runtimes\":[$RT27_1_DUO,$RT27_2_17PRO,$RT27_2_DUO,$RT27_0_B],\"devices\":{}}"
# 14. Mismo escenario con un iPhone 17 Pro YA creado en el 27.2: no se reutiliza; se crea en el 27.0.
caso device-en-27-2-no-gana 27.1 0 CREADO-iOS-27-0 0 1 0 \
  "{\"runtimes\":[$RT27_2_17PRO,$RT27_0_B],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-27-2\":[$(dev 'iPhone 17 Pro' EN272)]}}"
# 15. Solo hay runtimes más nuevos que el SDK y no se pide el modo estricto (job `tests`): se usa el
#     MENOS nuevo, con aviso y el preflight marcándolo.
LOG_TIENE="MÁS NUEVO que el SDK 27.1" \
caso solo-mas-nuevos-el-menos-nuevo 27.1 0 CREADO-iOS-27-2 0 1 0 \
  "{\"runtimes\":[$RT27_3_17PRO,$RT27_2_17PRO,$RT27_1_DUO],\"devices\":{}}"
# 16. Lo mismo en modo estricto (job `ui`): no se crea nada en un runtime donde el paquete no carga;
#     cuenta como vuelta sin runtime (reinicia y descarga una vez) y falla con el motivo.
HASTA_SDK=si LOG_TIENE="Un runtime más nuevo no vale aquí" \
caso estricto-sin-runtime-compatible 27.1 1 - 3 0 1 \
  "{\"runtimes\":[$RT27_2_17PRO,$RT27_1_DUO],\"devices\":{}}"
# 17. Modo estricto con el escenario real: el 27.2 se descarta con su motivo y gana el 27.0.
HASTA_SDK=si LOG_TIENE="más nuevo que el SDK 27.1 de este Xcode" \
caso estricto-imagen-1104 27.1 0 CREADO-iOS-27-0 0 1 0 \
  "{\"runtimes\":[$RT27_1_DUO,$RT27_2_17PRO,$RT27_2_DUO,$RT27_0_B],\"devices\":{}}"

# 18. La caída del 2026-11-16 (imagen 20261112.0361.1, run 43807611829): mismos runtimes que la
#     20261104, el iPhone 17 Pro se crea en el 27.0, pero xcodebuild no lo ofrece como destino. Se
#     excluye el 27.0 y se crea en el 27.2, que sí ve; el preflight lo marca como más nuevo.
NO_VE=CREADO-iOS-27-0 LOG_TIENE="xcodebuild no ve iPhone 17 Pro CREADO-iOS-27-0" \
SALIDA_TIENE="runtime=iOS 27.2 (24B8117)" \
caso imagen-1112-xcodebuild-no-ve-27-0 27.1 0 CREADO-iOS-27-2 0 2 0 \
  "{\"runtimes\":[$RT27_1_DUO,$RT27_2_17PRO,$RT27_2_DUO,$RT27_0_B],\"devices\":{}}"
# 19. Un device YA creado que xcodebuild no ve tampoco vale: se crea otro en el runtime siguiente.
NO_VE=VIEJO LOG_TIENE="xcodebuild ve iPhone 17 Pro CREADO-iOS-27-2" \
caso device-existente-invisible 27.1 0 CREADO-iOS-27-2 0 1 0 \
  "{\"runtimes\":[$RT27_2_17PRO,$RT27_0_B],\"devices\":{\"com.apple.CoreSimulator.SimRuntime.iOS-27-0\":[$(dev 'iPhone 17 Pro' VIEJO)]}}"
# 20. Modo estricto (job `ui`) con la imagen 20261112: el 27.2 no vale y el 27.0 no se ve. Falla con
#     la lista de lo que xcodebuild sí ve, sin descargar la plataforma (no arregla la visibilidad).
HASTA_SDK=si NO_VE=CREADO-iOS-27-0 LOG_TIENE="platform:iOS Simulator, arch:arm64, id:VISIBLE-272, OS:27.2, name:iPhone 17" \
caso estricto-imagen-1112-falla-claro 27.1 1 - 1 1 0 \
  "{\"runtimes\":[$RT27_1_DUO,$RT27_2_17PRO,$RT27_2_DUO,$RT27_0_B],\"devices\":{}}"
# 21. Ningún runtime deja un destino visible: exit 1 y el mensaje nombra los excluidos.
NO_VE="CREADO-iOS-27-0 CREADO-iOS-27-2" LOG_TIENE="Excluidos por no verse: com.apple.CoreSimulator.SimRuntime.iOS-27-0 com.apple.CoreSimulator.SimRuntime.iOS-27-2" \
caso nada-visible 27.1 1 - 1 2 0 \
  "{\"runtimes\":[$RT27_2_17PRO,$RT27_0_B],\"devices\":{}}"
# 22. `-showdestinations` no contesta: se avisa y se sigue con el device elegido (el build lo dirá).
DESTINOS_FALLA=si LOG_TIENE="no contestó; se sigue con CREADO-iOS-27-0 sin validar" \
caso destinos-sin-respuesta 27.1 0 CREADO-iOS-27-0 0 1 0 \
  "{\"runtimes\":[$RT27_2_17PRO,$RT27_0_B],\"devices\":{}}"
# 23-26. La imagen 20261216.0451.1 (2026-12-17, YAL-556): el 27.0 arranca y atasca la máquina.
IMG1216="{\"runtimes\":[$RT27_1_DUO,$RT27_2_17PRO,$RT27_2_DUO,$RT27_0_B],\"devices\":{}}"
IMAGEN=20261216.0451.1 LOG_TIENE="atasca la máquina con com.apple.CoreSimulator.SimRuntime.iOS-27-0" \
SALIDA_TIENE="runtime_id=com.apple.CoreSimulator.SimRuntime.iOS-27-2" \
caso imagen-1216-va-al-27-2 27.1 0 CREADO-iOS-27-2 0 1 0 "$IMG1216"
# En modo estricto con el SDK 27.1 se queda en el 27.0: en el 27.2 ese paquete de UI no carga.
IMAGEN=20261216.0451.1 HASTA_SDK=si \
caso imagen-1216-ui-sigue-en-27-0 27.1 0 CREADO-iOS-27-0 0 1 0 "$IMG1216"
# Otra imagen, anterior o posterior, no cambia.
IMAGEN=20261123.0387.2 \
caso otra-imagen-sigue-en-27-0 27.1 0 CREADO-iOS-27-0 0 1 0 "$IMG1216"
# SIM_EXCLUIR: lo que usa `ci-simulador-fondo.sh otro` tras un corte en una imagen sin apuntar.
IMAGEN=20270101.0001.1 EXCLUIR=com.apple.CoreSimulator.SimRuntime.iOS-27-0 \
caso excluir-a-mano 27.1 0 CREADO-iOS-27-2 0 1 0 "$IMG1216"
# 27. La UI desde el 2026-12-23 (YAL-713): con el SDK 27.2, el modo estricto elige el 27.2 de esa imagen
#     (no el 27.0, que la atasca) y el runtime 27.2 que solo trae el Duo no estorba.
IMAGEN=20261216.0451.1 HASTA_SDK=si LOG_TIENE="casa con el SDK" \
SALIDA_TIENE="runtime_id=com.apple.CoreSimulator.SimRuntime.iOS-27-2" \
caso imagen-1216-ui-con-sdk-27-2 27.2 0 CREADO-iOS-27-2 0 1 0 "$IMG1216"

echo
if [ "$fallos" -eq 0 ]; then echo "ci-simulador: 27/27 verdes"; else echo "ci-simulador: $fallos en rojo"; exit 1; fi
