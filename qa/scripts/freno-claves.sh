#!/bin/bash
# freno-claves.sh — no deja commitear un archivo de claves (.env, .pem, .key, .p8, .p12, Secrets.xcconfig…).
#
# Mira los NOMBRES de lo que está en el índice, no el contenido: caza el descuido de añadir el archivo
# entero, no una clave pegada dentro de otro.
#
# Sustituye al filtro que vivía escrito en `.claude/settings.json` y que no frenó nunca (medido el
# 2026-12-22 con Claude Code 2.1.356). El patrón casaba; fallaban las otras dos piezas:
#   · su `matcher` era `Bash(git commit*)`, y `matcher` compara el nombre de la herramienta (`Bash`).
#     El filtro por comando va en `if`.
#   · salía con 1, y un hook PreToolUse solo bloquea con 2. Por eso aquí se sale con 2: a git le vale
#     cualquier cosa distinta de 0.
#
# Quitar del repo un archivo de claves (borrado, o renombrado a un nombre permitido) sí pasa.
#
#   bash qa/scripts/freno-claves.sh
#
# Exit: 0 = nada sensible en el índice · 2 = lo hay, o no se pudo leer el índice.
# Banco: `qa/scripts/freno-claves-test.sh`.
set -uo pipefail
shopt -s nocasematch

# Fuera de un repo no hay índice que mirar (un `cd otro && git commit` lanzado desde una carpeta suelta).
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

es_sensible() { # nombre sin carpeta
    case "$1" in
        *.example|*.sample|*.template) return 1 ;;                 # plantillas sin valores
        .env|.env.*|*.env|.dev.vars|.dev.vars.*) return 0 ;;       # variables de entorno
        *.pem|*.key|*.p8|*.p8.txt|*.p12|*.pfx) return 0 ;;         # claves y certificados
        id_rsa|id_ecdsa|id_ed25519|.netrc) return 0 ;;             # accesos de la máquina
        secrets.xcconfig|secrets.*.xcconfig) return 0 ;;           # claves de la app
    esac
    return 1
}

LISTA=$(mktemp "${TMPDIR:-/tmp}/freno-claves.XXXXXX") || exit 2
trap 'rm -f "$LISTA"' EXIT
# `-z`: sin él, git escribe entre comillas los nombres con tildes y el final deja de casar.
# `--no-renames` y sin borrados (`d`): un renombre cuenta por su nombre nuevo.
if ! git diff --cached --name-only --no-renames --diff-filter=d -z > "$LISTA"; then
    echo "BLOCKED: no se pudo leer el índice para buscar archivos de claves." >&2
    exit 2
fi

malos=()
while IFS= read -r -d '' ruta; do
    es_sensible "${ruta##*/}" && malos+=("$ruta")
done < "$LISTA"
[ "${#malos[@]}" -eq 0 ] && exit 0

{
    echo "BLOCKED: hay archivos de claves en el commit:"
    printf '         %s\n' "${malos[@]}"
    echo "         Sácalos con: git rm --cached <archivo>  (el del disco se queda)."
    echo "         Una plantilla sin valores se llama .example, .sample o .template."
} >&2
exit 2
