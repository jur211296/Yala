#!/usr/bin/env bash
# Banco de qa/scripts/bash-variable-pegada.sh (2026-12-03). Corre en el job `coverage-index`.
#
#   bash qa/scripts/bash-variable-pegada-test.sh
#
# Siete casos con ficheros de juguete, el repo real (tiene que salir limpio) y, si la máquina tiene
# el bash 3.x de macOS, la prueba del fenómeno: el script de juguete muere de verdad con
# «unbound variable» en en_US.UTF-8 y su versión con llaves no. En Linux ese último caso se salta
# y lo dice: allí el bash 5 no tiene el fallo, que es justo por lo que hace falta el detector.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
S="$AQUI/bash-variable-pegada.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fallos=0
ok()  { echo "ok   $1"; }
mal() { echo "MAL  $1${2:+ — $2}"; fallos=$((fallos + 1)); }

# caso NOMBRE RC_ESPERADO TEXTO_ESPERADO CONTENIDO
caso() {
  local nombre="$1" rc_esp="$2" texto="$3" f="$T/$1.sh"
  printf '%s\n' "$4" > "$f"
  local salida rc
  salida=$(cd "$AQUI" && bash "$S" "$f" 2>&1); rc=$?
  if [ "$rc" != "$rc_esp" ]; then mal "$nombre" "rc ${rc}, esperaba ${rc_esp}: ${salida}"; return; fi
  if [ -n "$texto" ] && ! printf '%s' "$salida" | grep -qF -- "$texto"; then mal "$nombre" "falta «${texto}» en: ${salida}"; return; fi
  ok "$nombre"
}

caso pegada-comillas 1 ":4: escribe" $'#!/bin/bash\nset -u\nX=hola\necho "no hay «$X» aquí"'  # variable-pegada: literal
caso pegada-puntos   1 "PEGADA"      $'#!/bin/bash\nX=1\necho "va $X…"'  # variable-pegada: literal
caso con-llaves      0 "sin variables pegadas" $'#!/bin/bash\nset -u\nX=hola\necho "«${X}» y ${X}…"'
caso con-espacio     0 ""            $'#!/bin/bash\nX=1\necho "$X — bien"'
caso comentario      0 ""            $'#!/bin/bash\n  # un ejemplo: "$X»" no vale\ntrue'  # variable-pegada: literal
caso literal-marcado 0 ""            $'#!/bin/bash\necho \'$X»\'  # variable-pegada: literal'
caso sintaxis        1 "SINTAXIS"    $'#!/bin/bash\nif true; then\necho sin fi'

# El repo real: ningún script de qa/ ni de los hooks puede tener una.
salida=$(cd "$AQUI" && bash "$S" 2>&1); rc=$?
if [ "$rc" = 0 ]; then ok "repo real (${salida##*: })"; else mal "repo real" "$salida"; fi

# La prueba del fenómeno, solo con el bash 3.x de macOS.
if [ -x /bin/bash ] && /bin/bash -c '[ "${BASH_VERSINFO[0]}" -lt 4 ]' && locale -a 2>/dev/null | grep -x 'en_US.UTF-8' >/dev/null; then
  printf '%s\n' '#!/bin/bash' 'set -u' 'X=hola' 'echo "«$X»"' > "$T/muere.sh"  # variable-pegada: literal
  printf '%s\n' '#!/bin/bash' 'set -u' 'X=hola' 'echo "«${X}»"' > "$T/vive.sh"
  muere=$(LC_ALL=en_US.UTF-8 /bin/bash "$T/muere.sh" 2>&1)
  if [[ "$muere" == *"unbound variable"* ]]; then ok "bash 3.2 muere con la pegada"; else mal "bash 3.2 muere con la pegada" "ya no muere: revisa si el detector sigue haciendo falta"; fi
  if [ "$(LC_ALL=en_US.UTF-8 /bin/bash "$T/vive.sh" 2>&1)" = "«hola»" ]; then ok "bash 3.2 vive con llaves"; else mal "bash 3.2 vive con llaves"; fi
else
  echo "salto bash 3.2: esta máquina no tiene el bash de macOS (normal en el CI de ubuntu)"
fi

[ "$fallos" -eq 0 ] && { echo "bash-variable-pegada-test: todo verde"; exit 0; }
echo "bash-variable-pegada-test: ${fallos} fallo(s)"; exit 1
