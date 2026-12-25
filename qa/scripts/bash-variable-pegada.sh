#!/usr/bin/env bash
# Caza en los scripts de shell del repo la variable pegada a un carácter no ASCII («$VAR»», «$VAR…»)
# y los errores de sintaxis (`bash -n`). Lo corre el job `coverage-index` (2026-12-03, lote D de
# hallazgos de 2.3.1) y, por `gate-ci-checks.sh`, el `/gate` en local.
#
#   bash qa/scripts/bash-variable-pegada.sh              # todo el repo menos marketing/
#   bash qa/scripts/bash-variable-pegada.sh F [F …]      # solo esos ficheros (lo usa el banco)
#
# POR QUÉ. El bash 3.2 de macOS, con un locale UTF-8 (`LC_ALL=en_US.UTF-8`, como en el runner y en
# la Terminal), lee el primer byte de «»» (0xC2) como parte del NOMBRE de la variable: `"$X»"` pide
# la variable `X\xC2`, que no existe, y con `set -u` el script muere con «X?: unbound variable».
# Medido el 2026-12-03 con /bin/bash 3.2.57: muere en en_US.UTF-8 y pasa en LC_ALL=C. En Linux
# (bash 5) no pasa nunca, así que el CI de ubuntu no lo veía. Los bancos lo escribían sobre todo en
# el mensaje de un rojo: solo morían el día que tenían algo que contar. La forma buena es `${X}»`.
#
# Se miran los `*.sh` del árbol y los ficheros sin extensión cuyo shebang es sh o bash (los hooks): los versionados y
# también los NUEVOS que Git no ignora. El `/gate` corre antes del `git add`, así que un script recién creado salía en
# verde en local y caía después en GitHub (PR #1700, 24-dic-2026).
# Las líneas de comentario no cuentan. Un literal a propósito (entre comillas simples) se marca
# con `# variable-pegada: literal` al final de la línea.
#
# Sale 0 si no hay nada, 1 si hay algo (con `fichero:línea` de cada caso) y 2 si no puede mirar.
set -uo pipefail

RAIZ="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "bash-variable-pegada: no estoy en un repo git" >&2; exit 2; }

FICHEROS=()
if [ $# -gt 0 ]; then
  FICHEROS=("$@")
else
  cd "$RAIZ" || exit 2
  # marketing/ es de otro agente (Lola) y su CI no pasa por aquí.
  while IFS= read -r f; do FICHEROS+=("$f"); done < <(
    { git ls-files --cached --others --exclude-standard -- '*.sh'
      git grep --untracked -n -E '^#!.*[/ ](ba)?sh([[:space:]]|$)' -- ':!*.sh' | grep -E '^[^:]+:1:' | cut -d: -f1
    } | grep -v '^marketing/' | sort -u)
fi

[ "${#FICHEROS[@]}" -gt 0 ] || { echo "bash-variable-pegada: no hay ficheros que mirar" >&2; exit 2; }

BASH_N="/bin/bash"; [ -x "$BASH_N" ] || BASH_N="bash"
mal=0
for f in "${FICHEROS[@]}"; do
  [ -f "$f" ] || { echo "bash-variable-pegada: no existe $f" >&2; mal=1; continue; }
  if ! salida=$("$BASH_N" -n "$f" 2>&1); then
    echo "SINTAXIS $f: $salida"; mal=1
  fi
  # LC_ALL=C: cada byte es un carácter, y los ≥0x80 no son ni ASCII imprimible ni de control.
  casos=$(LC_ALL=C grep -nE '\$[A-Za-z_][A-Za-z0-9_]*[^ -~[:cntrl:]]' "$f" \
          | LC_ALL=C grep -vE '^[0-9]+:[[:space:]]*#' \
          | LC_ALL=C grep -v '# variable-pegada: literal' || true)
  if [ -n "$casos" ]; then
    while IFS= read -r c; do echo "PEGADA $f:${c%%:*}: escribe \${VAR} delante de un carácter no ASCII"; done <<< "$casos"
    mal=1
  fi
done

if [ "$mal" -eq 0 ]; then
  echo "bash-variable-pegada: ${#FICHEROS[@]} scripts sin variables pegadas y con sintaxis válida"
fi
exit "$mal"
