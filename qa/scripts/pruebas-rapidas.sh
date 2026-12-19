#!/bin/bash
# Pruebas filtradas sin recompilar: compila UNA vez y reusa esa compilación mientras el código
# no cambie.
#
#   bash qa/scripts/pruebas-rapidas.sh compilar [--solo-unitarias] [--con-modulo] [--sim UDID]
#   bash qa/scripts/pruebas-rapidas.sh probar -only-testing:YalaTests/MiSuite [más filtros] [--con-modulo] [--sim UDID]
#   bash qa/scripts/pruebas-rapidas.sh estado
#   bash qa/scripts/pruebas-rapidas.sh apagar [--sim UDID]
#
# ## Por qué existe (11-dic-2026)
#
# Medido en los transcripts de una semana de sesiones de Yala: una corrida filtrada con
# `xcodebuild test -only-testing:…` tarda 7,5 min de media porque recompila; la misma con
# `test-without-building` sobre una compilación hecha, 1,9 min. Hubo 281 corridas filtradas esa
# semana. Cada sesión armaba los comandos a mano y casi siempre recompilaba.
#
# ## Qué garantiza, y por qué cada cosa
#
# - **La huella decide si se reusa.** `compilar` guarda la huella de lo compilado: el HEAD más el
#   diff contra HEAD y los ficheros nuevos de todo lo que entra en el binario (se excluyen docs,
#   tickets, qa, scripts, marketing, web y los `.md`). `probar` la recalcula: si coincide, corre
#   `test-without-building` con el `.xctestrun` guardado; si no, recompila primero y lo dice.
#   El HEAD cuenta aunque el diff sea igual: las pruebas de cableado leen el `.swift` del árbol
#   por `#filePath`, y un binario de otro HEAD les da rojos falsos.
# - **Un build fallido nunca deja correr el binario anterior.** La huella se borra ANTES de
#   compilar y solo se escribe si `xcodebuild` sale 0 y dice `TEST BUILD SUCCEEDED`. Un build
#   cortado a mano tampoco deja huella (deja un `.app` sin `Info.plist`).
# - **Destino por id, nunca genérico.** `generic/platform=iOS Simulator` compila también x86_64:
#   el doble de tiempo y +4 GB de disco (medido en la Mini el 18-nov).
# - **El build va fuera del turno del simulador y sin simulador encendido** (pipeline serial de
#   la flota): si el simulador está encendido y nadie tiene el turno, se apaga antes de compilar;
#   si otra sesión tiene el turno, no se toca y se compila igual. La corrida sí va dentro del
#   turno (`sim-lock.sh`), con el arranque del simulador incluido.
# - **60 s entre dos corridas seguidas sobre el mismo simulador**: pegadas, la segunda muere con
#   `RequestDenied … Busy` y cero casos.
# - **`--solo-unitarias`** compila solo `YalaTests` (~1 min frente a ~15 con `YalaUITests`). Si
#   después pides un filtro de `YalaUITests`, recompila con todo y lo dice.
# - **El módulo de `YalaTests` sale vacío** (18-dic-2026). El build pasa por el espejo del
#   toolchain de `ci-swift-frontend.sh`, el mismo que usa el CI: los objetos de cada prueba se
#   compilan enteros, pero el `-emit-module` de `YalaTests` (un solo proceso con todas las
#   fuentes, que crece al cuadrado con las macros `@Test`) recibe un fichero vacío. Nadie importa
#   ese módulo. Se usa el espejo (`--espejo DIR`) y no el script suelto: suelto, el build en frío
#   cae con «ZIPFoundation.abi.json couldn't be opened». Lo único que se pierde es depurar las
#   pruebas con lldb sobre ese build: para eso, **`--con-modulo`** compila con el módulo entero.
#   Pasar de vacío a entero borra el módulo guardado para que el build lo vuelva a emitir (el
#   build no ve el cambio de compilador), y `probar --con-modulo` recompila si lo guardado era
#   vacío. Si el espejo no se puede montar, compila con el módulo entero y lo dice.
#
# ## Salida y exit
#
# Cuatro líneas: compilación (reusada o su tiempo), corrida (su tiempo), casos ejecutados y
# resultado. El log entero queda en `<derived data>/pruebas-rapidas/logs/`.
#
#   0  verde, con casos ejecutados
#   65 fallo de test (hay líneas de fallo: mira el test)
#   70 infraestructura: el runner no arrancó, el simulador cayó, cero líneas de caso
#   3  cero casos con exit 0 («Executed 0 tests»): el filtro no casó con ninguna suite
#   4  el build falló: no se corrió nada
#   2  error de uso o de entorno
#
# Variables: `PRUEBAS_RAPIDAS_DD` (derived data; por defecto `.deriveddata/pruebas-rapidas` del
# árbol), `YALA_SIM_UDID` (simulador), `PRUEBAS_RAPIDAS_PAUSA` (segundos entre corridas, 60),
# `PRUEBAS_RAPIDAS_FRONTEND` (el envoltorio del compilador; por defecto `ci-swift-frontend.sh`).
#
# Banco: `qa/scripts/pruebas-rapidas-test.sh`, con `xcodebuild` y `xcrun` de mentira.
set -u

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SIM_LOCK="$RAIZ/qa/scripts/sim-lock.sh"
FRONTEND="${PRUEBAS_RAPIDAS_FRONTEND:-$RAIZ/qa/scripts/ci-swift-frontend.sh}"
DD="${PRUEBAS_RAPIDAS_DD:-$RAIZ/.deriveddata/pruebas-rapidas}"
ESTADO="$DD/pruebas-rapidas"
PAUSA="${PRUEBAS_RAPIDAS_PAUSA:-60}"
SCHEME="Yala Dev"
PROYECTO="$RAIZ/Yala.xcodeproj"
SIM_POR_DEFECTO="iPhone 17 Pro"

# Lo que NO entra en el binario. Un cambio aquí no obliga a recompilar.
EXCLUIDOS=(docs tickets encargos marketing Web qa scripts .claude capturas ficha-app-store
           gateway webapp panel tools mcp)

uso() {
  sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
}

muere() { echo "⛔ $*" >&2; exit 2; }

ahora() { date +%s; }

duracion() {
  local s="$1"
  if [ "$s" -ge 60 ]; then printf '%d min %02d s' $((s / 60)) $((s % 60)); else printf '%d s' "$s"; fi
}

# ── Destino ──────────────────────────────────────────────────────────────────────────────
UDID="${YALA_SIM_UDID:-}"

validar_udid() {
  case "$1" in
    *generic*|*Generic*)
      muere "destino genérico rechazado: compila también x86_64 (el doble de tiempo y +4 GB). Usa el id del simulador: --sim <udid>." ;;
  esac
  echo "$1" | grep -Eq '^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$' \
    || muere "«${1}» no es el id de un simulador (xcrun simctl list devices)."
}

udid_de_destino() {
  # Acepta 'platform=iOS Simulator,id=<udid>' y devuelve el udid.
  case "$1" in
    *generic*|*Generic*) validar_udid "$1" ;;
  esac
  local id
  id="$(echo "$1" | sed -n 's/.*id=\([^,]*\).*/\1/p')"
  [ -n "$id" ] || muere "el destino «${1}» no lleva id=: usa 'platform=iOS Simulator,id=<udid>'."
  echo "$id"
}

estado_sim() {
  # Imprime el estado del simulador (Booted, Shutdown…) o nada si no existe.
  xcrun simctl list devices -j 2>/dev/null | python3 -c '
import json, sys
udid = sys.argv[1]
try:
    datos = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for lista in datos.get("devices", {}).values():
    for d in lista:
        if d.get("udid") == udid:
            print(d.get("state", ""))
            sys.exit(0)
' "$1"
}

resolver_sim() {
  if [ -n "$UDID" ]; then validar_udid "$UDID"; return; fi
  UDID="$(xcrun simctl list devices available -j 2>/dev/null | python3 -c '
import json, sys
nombre = sys.argv[1]
try:
    datos = json.load(sys.stdin)
except Exception:
    sys.exit(0)
cands = [d for l in datos.get("devices", {}).values() for d in l
         if d.get("name") == nombre and d.get("isAvailable", True)]
cands.sort(key=lambda d: d.get("state") != "Booted")
if cands:
    print(cands[0]["udid"])
' "$SIM_POR_DEFECTO")"
  [ -n "$UDID" ] || muere "no encuentro un «${SIM_POR_DEFECTO}» disponible. Pasa --sim <udid>."
  validar_udid "$UDID"
}

# ── Huella ───────────────────────────────────────────────────────────────────────────────
huella_actual() {
  local ps=(.)
  local e
  for e in "${EXCLUIDOS[@]}"; do ps+=(":(exclude)$e"); done
  ps+=(":(exclude)*.md")
  git -C "$RAIZ" rev-parse HEAD >/dev/null 2>&1 || return 2
  (
    cd "$RAIZ" || exit 2
    git rev-parse HEAD || exit 2
    git diff HEAD --binary -- "${ps[@]}"
    git ls-files -o --exclude-standard -z -- "${ps[@]}" | while IFS= read -r -d '' f; do
      printf '%s\n' "$f"
      shasum -a 256 "$f" 2>/dev/null | cut -d' ' -f1
    done
  ) | shasum -a 256 | cut -d' ' -f1
}

leer() { if [ -f "$ESTADO/$1" ]; then cat "$ESTADO/$1"; fi; }

# ── Compilar ─────────────────────────────────────────────────────────────────────────────
SEG_COMPILAR=""
MODULO_HECHO=""

borrar_modulo_de_pruebas() {
  # El build no sabe que cambió el compilador: si lo guardado se emitió vacío y ahora se quiere
  # entero, hay que quitar el módulo para que lo vuelva a emitir.
  [ -d "$DD/Build/Intermediates.noindex" ] || return 0
  find "$DD/Build/Intermediates.noindex" -path '*YalaTests.build*' \
    \( -name 'YalaTests.swiftmodule' -o -name 'YalaTests.swiftdoc' -o -name 'YalaTests.abi.json' \
       -o -name 'YalaTests.swiftsourceinfo' -o -name 'YalaTests-Swift.h' \) \
    -prune -exec rm -rf {} + 2>/dev/null
}

apagar_si_libre() {
  # Pipeline serial: sin simulador encendido durante el build. Solo se apaga si NADIE tiene el
  # turno; si otra sesión lo tiene, está corriendo encima y apagarlo le mataría la corrida.
  [ "$(estado_sim "$UDID")" = "Booted" ] || return 0
  if bash "$SIM_LOCK" --quiet --timeout 1 -- xcrun simctl shutdown "$UDID" >/dev/null 2>&1; then
    echo "· Apagué el simulador para compilar (pipeline serial)."
  else
    echo "· El simulador está encendido y otra sesión tiene el turno: no lo toco, compilo igual."
  fi
}

compilar() {
  local modo="$1"
  mkdir -p "$ESTADO/logs" || muere "no puedo crear $ESTADO"
  # Primero se invalida: si el build falla o se corta, no queda huella que reusar.
  rm -f "$ESTADO/huella" "$ESTADO/xctestrun" "$ESTADO/modo"
  [ -f "$RAIZ/Secrets.xcconfig" ] || echo "· Ojo: falta Secrets.xcconfig en el árbol; el build va a fallar (cópialo de ~/Yala)." >&2
  apagar_si_libre
  local huella log t0 codigo
  huella="$(huella_actual)" || muere "no pude calcular la huella (¿es un repo git?)."
  log="$ESTADO/logs/compilar-$(date +%Y%m%d-%H%M%S).log"
  local filtro=()
  [ "$modo" = "unitarias" ] && filtro=(-only-testing:YalaTests)
  # Módulo de YalaTests vacío salvo --con-modulo (cabecera). Se decide antes de borrar el estado.
  local exec_frontend="" previo_modulo
  previo_modulo="$(leer modulo-guardado)"
  MODULO_HECHO="entero"
  if [ "$CON_MODULO" != 1 ]; then
    if exec_frontend="$(bash "$FRONTEND" --espejo "$ESTADO/toolchain-espejo" 2>"$ESTADO/logs/espejo.err")" \
        && [ -x "$exec_frontend" ]; then
      MODULO_HECHO="vacío"
    else
      exec_frontend=""
      echo "· No pude montar el espejo del compilador ($(head -1 "$ESTADO/logs/espejo.err" 2>/dev/null)): compilo con el módulo de pruebas entero." >&2
    fi
  fi
  if [ "$MODULO_HECHO" = entero ] && [ "$previo_modulo" != entero ]; then
    borrar_modulo_de_pruebas
  fi
  rm -f "$ESTADO/modulo-guardado"
  t0="$(ahora)"
  (cd "$RAIZ" && if [ -n "$exec_frontend" ]; then export SWIFT_DRIVER_SWIFT_FRONTEND_EXEC="$exec_frontend"; fi && xcodebuild build-for-testing \
      -project "$PROYECTO" -scheme "$SCHEME" \
      -destination "platform=iOS Simulator,id=$UDID" \
      -derivedDataPath "$DD" -jobs 2 \
      ${filtro[@]+"${filtro[@]}"}) >"$log" 2>&1
  codigo=$?
  SEG_COMPILAR=$(( $(ahora) - t0 ))
  if [ "$codigo" -ne 0 ] || ! grep -q 'TEST BUILD SUCCEEDED' "$log"; then
    echo "✘ El build falló (exit ${codigo}, $(duracion "$SEG_COMPILAR")). No se corre nada." >&2
    # Solo los errores del compilador («fichero:l:c: error:»); `error:` a secas caza código citado.
    grep -E '(^|: )error: ' "$log" | head -5 >&2
    echo "  Log: $log" >&2
    exit 4
  fi
  local xtr
  xtr="$(ls -t "$DD"/Build/Products/*.xctestrun 2>/dev/null | head -1)"
  if [ -z "$xtr" ]; then
    echo "✘ El build dijo SUCCEEDED pero no dejó ningún .xctestrun en $DD/Build/Products. No se corre nada." >&2
    exit 4
  fi
  echo "$xtr" >"$ESTADO/xctestrun"
  echo "$modo" >"$ESTADO/modo"
  echo "$huella" >"$ESTADO/huella"
  echo "$MODULO_HECHO" >"$ESTADO/modulo-guardado"
  if [ "$modo" = unitarias ]; then
    echo "✓ Compilación: $(duracion "$SEG_COMPILAR") (solo YalaTests; módulo de pruebas ${MODULO_HECHO})."
  else
    echo "✓ Compilación: $(duracion "$SEG_COMPILAR") (YalaTests y YalaUITests; módulo de pruebas ${MODULO_HECHO})."
  fi
}

# ── Probar ───────────────────────────────────────────────────────────────────────────────
# Corre DENTRO del turno del simulador (lo llama sim-lock.sh): arranca el simulador si hace
# falta, respeta la pausa entre corridas y lanza test-without-building.
en_turno() {
  local xtr="$1" log="$2"; shift 2
  if [ "$(estado_sim "$UDID")" != "Booted" ]; then
    xcrun simctl boot "$UDID" >/dev/null 2>&1
    xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1
  fi
  local ultima espera
  ultima="$(leer ultima-corrida)"
  if [ -n "$ultima" ] && [ "$PAUSA" -gt 0 ]; then
    espera=$(( ultima + PAUSA - $(ahora) ))
    if [ "$espera" -gt 0 ]; then
      echo "· Espero ${espera} s: dos corridas pegadas sobre el mismo simulador salen «Busy»." >&2
      sleep "$espera"
    fi
  fi
  (cd "$RAIZ" && xcodebuild test-without-building \
      -xctestrun "$xtr" \
      -destination "platform=iOS Simulator,id=$UDID" \
      -parallel-testing-enabled NO "$@") >"$log" 2>&1
  local codigo=$?
  ahora >"$ESTADO/ultima-corrida"
  return "$codigo"
}

contar_casos() {
  # Sin anclar en ^: los print de la app parten las líneas del reporter.
  python3 - "$1" <<'PY'
import re, sys
texto = open(sys.argv[1], encoding="utf-8", errors="replace").read()
n = 0
for m in re.finditer(r"Test run with (\d+) tests?", texto):
    n = max(n, int(m.group(1)))
for m in re.finditer(r"Executed (\d+) tests?", texto):
    n = max(n, int(m.group(1)))
if n == 0:
    n = len(re.findall(r"Test Case '[^']+' (?:passed|failed)", texto))
print(n)
PY
}

probar() {
  local filtros=("$@")
  [ ${#filtros[@]} -gt 0 ] || muere "probar necesita al menos un filtro: -only-testing:YalaTests/<Suite>. La suite completa no va por aquí."
  local f quiere_ui=0
  for f in "${filtros[@]}"; do
    case "$f" in
      -destination*|*generic/platform*) muere "el destino lo pone el script (--sim <udid>); no lo pases en los filtros." ;;
      -only-testing:YalaUITests*) quiere_ui=1 ;;
    esac
  done

  mkdir -p "$ESTADO/logs" || muere "no puedo crear $ESTADO"
  local huella guardada modo xtr
  huella="$(huella_actual)" || muere "no pude calcular la huella (¿es un repo git?)."
  guardada="$(leer huella)"
  modo="$(leer modo)"
  xtr="$(leer xctestrun)"

  local motivo=""
  if [ -z "$guardada" ]; then
    motivo="no hay compilación guardada"
  elif [ "$guardada" != "$huella" ]; then
    motivo="el código cambió desde la última compilación"
  elif [ -z "$xtr" ] || [ ! -f "$xtr" ]; then
    motivo="falta el .xctestrun de la última compilación"
  elif [ "$quiere_ui" = 1 ] && [ "$modo" = "unitarias" ]; then
    motivo="pides YalaUITests y la compilación fue solo de YalaTests"
  elif [ "$CON_MODULO" = 1 ] && [ "$(leer modulo-guardado)" != entero ]; then
    motivo="pides --con-modulo y la compilación guardada tiene el módulo de pruebas vacío"
  fi

  local compilacion
  if [ -n "$motivo" ]; then
    local nuevo_modo="unitarias"
    [ "$quiere_ui" = 1 ] && nuevo_modo="todo"
    [ "$modo" = "todo" ] && nuevo_modo="todo"
    echo "↻ Recompilo antes de probar: ${motivo}."
    compilar "$nuevo_modo" >/dev/null
    xtr="$(leer xctestrun)"
    compilacion="$(duracion "$SEG_COMPILAR") (recompilada)"
  else
    compilacion="reusada, 0 s"
  fi

  local log t0 codigo seg
  log="$ESTADO/logs/probar-$(date +%Y%m%d-%H%M%S).log"
  t0="$(ahora)"
  bash "$SIM_LOCK" -- bash "${BASH_SOURCE[0]}" _en-turno --sim "$UDID" "$xtr" "$log" "${filtros[@]}"
  codigo=$?
  seg=$(( $(ahora) - t0 ))

  local casos=0
  [ -f "$log" ] && casos="$(contar_casos "$log")"

  local resultado salida
  if [ "$codigo" -eq 0 ] && [ "$casos" -gt 0 ]; then
    resultado="✓ verde"; salida=0
  elif [ "$codigo" -eq 0 ]; then
    resultado="✘ CERO casos con exit 0: el filtro no casó con ninguna suite (-only-testing filtra por el tipo, no por el fichero)"; salida=3
  elif [ "$codigo" -eq 65 ] && grep -Eq "Test Case '[^']+' failed|✘ Test .* failed|recorded an issue" "$log" 2>/dev/null; then
    resultado="✘ fallo de test (exit 65): mira las líneas de fallo"; salida=65
  else
    resultado="✘ infraestructura (exit ${codigo}, sin línea de fallo): no hay veredicto, el test no es sospechoso"; salida=70
  fi

  echo "Compilación: $compilacion"
  echo "Corrida:     $(duracion "$seg")"
  echo "Casos:       $casos"
  echo "Resultado:   $resultado"
  if [ "$salida" -ne 0 ]; then
    grep -E "Test Case '[^']+' failed|✘ Test .* failed|(^|: )error: " "$log" 2>/dev/null | head -8
  fi
  echo "Log:         $log"
  exit "$salida"
}

# ── Despacho ─────────────────────────────────────────────────────────────────────────────
[ $# -gt 0 ] || { uso; exit 2; }
ORDEN="$1"; shift

SOLO_UNIT=0
CON_MODULO=0
RESTO=()
while [ $# -gt 0 ]; do
  case "$1" in
    --sim)     [ $# -ge 2 ] || muere "--sim necesita un udid"; UDID="$2"; shift 2 ;;
    --destino) [ $# -ge 2 ] || muere "--destino necesita un valor"; UDID="$(udid_de_destino "$2")" || exit 2; shift 2 ;;
    --solo-unitarias) SOLO_UNIT=1; shift ;;
    --con-modulo) CON_MODULO=1; shift ;;
    -h|--help) uso; exit 0 ;;
    *) RESTO+=("$1"); shift ;;
  esac
done

case "$ORDEN" in
  compilar)
    [ ${#RESTO[@]} -eq 0 ] || muere "compilar no acepta «${RESTO[0]}». Los filtros van en probar."
    resolver_sim
    if [ "$SOLO_UNIT" = 1 ]; then compilar unitarias; else compilar todo; fi ;;
  probar)
    resolver_sim
    probar ${RESTO[@]+"${RESTO[@]}"} ;;
  _en-turno)
    validar_udid "$UDID"
    en_turno ${RESTO[@]+"${RESTO[@]}"}; exit $? ;;
  estado)
    resolver_sim
    GUARDADA="$(leer huella)"
    if [ -n "$GUARDADA" ] && [ "$GUARDADA" = "$(huella_actual)" ]; then
      echo "✓ La compilación guardada vale para el árbol de ahora ($(leer modo)). probar no recompila."
    elif [ -n "$GUARDADA" ]; then
      echo "↻ El código cambió desde la última compilación: el próximo probar recompila."
    else
      echo "· No hay compilación guardada: corre compilar."
    fi
    echo "  Simulador ${UDID}: $(estado_sim "$UDID")"
    echo "  Derived data: $DD" ;;
  apagar)
    resolver_sim
    if [ "$(estado_sim "$UDID")" = "Booted" ]; then
      bash "$SIM_LOCK" --quiet -- xcrun simctl shutdown "$UDID" && echo "✓ Simulador apagado."
    else
      echo "· El simulador ya estaba apagado."
    fi ;;
  -h|--help|ayuda) uso; exit 0 ;;
  *) echo "⛔ orden desconocida: $ORDEN" >&2; uso; exit 2 ;;
esac
