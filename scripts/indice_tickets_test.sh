#!/usr/bin/env bash
# Banco de scripts/indice_tickets.py: que el índice de tickets cuadre con el disco y que una segunda pasada no
# cambie nada. Trabaja sobre un repo temporal; no toca el árbol.
#
# Por qué: el índice se desfasó sin avisar (hallazgo h-0a040224d4): tickets sin fila, filas de tickets borrados y
# un separador |---| en mitad de la tabla que dejaba el conteo en 247 con 1.639 filas.
#
# Uso: bash scripts/indice_tickets_test.sh
set -u
cd "$(dirname "$0")/.."
SCRIPT="$PWD/scripts/indice_tickets.py"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fallos=0; casos=0

ok()   { casos=$((casos+1)); echo "ok   $1"; }
mal()  { casos=$((casos+1)); fallos=$((fallos+1)); echo "MAL  $1"; }
mira() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

R="$TMP/repo"; mkdir -p "$R/docs" "$R/tickets/backlog" "$R/tickets/done" "$R/tickets/qa" "$R/tickets/recorrido-x"
touch "$R/tickets/backlog/2026-12-03-nuevo.md" "$R/tickets/done/viejo.md" "$R/tickets/qa/movido.md" \
      "$R/tickets/done/2026-12-01-otro-nuevo.md" "$R/tickets/recorrido-x/README.md"
cat > "$R/docs/TICKETS.md" <<'EOF'
# Tickets

Texto de cabecera.

## Index (7)

| id | status | path |
| viejo | done | tickets/done/viejo.md |
|---|---|---|
| movido | backlog | tickets/backlog/movido.md |
| borrado | done | tickets/done/borrado.md |
| viejo | done | tickets/done/viejo.md |

Texto de después.
EOF

python3 "$SCRIPT" --repo "$R" > "$TMP/o1"; c1=$?
mira "comprobar sale 1 si no cuadra" '[ $c1 -eq 1 ]'
mira "nombra el separador" 'grep -q "separador" "$TMP/o1"'
mira "nombra la fila sin ticket" 'grep -q "fila sin ticket en disco: borrado" "$TMP/o1"'
mira "nombra la fila repetida" 'grep -q "fila repetida: viejo" "$TMP/o1"'
mira "nombra el ticket movido" 'grep -q "estado o ruta viejos: movido" "$TMP/o1"'
mira "nombra el ticket sin fila" 'grep -q "ticket sin fila: tickets/backlog/2026-12-03-nuevo.md" "$TMP/o1"'
mira "ignora carpetas que no son de estado" '! grep -q "recorrido-x" "$TMP/o1"'

python3 "$SCRIPT" --repo "$R" --apply > /dev/null
T="$R/docs/TICKETS.md"
mira "encabezado con el número de filas" 'grep -qx "## Index (4)" "$T"'
mira "sin separador dentro de la tabla" '! grep -q "^|---" "$T"'
mira "lo nuevo arriba, el más reciente primero" \
  '[ "$(grep -A1 "^| id | status | path |" "$T" | tail -1)" = "| 2026-12-03-nuevo | backlog | tickets/backlog/2026-12-03-nuevo.md |" ]'
mira "la fila movida lleva su carpeta nueva" 'grep -qx "| movido | qa | tickets/qa/movido.md |" "$T"'
mira "la fila sin ticket se va" '! grep -q "borrado" "$T"'
mira "sin filas repetidas" '[ "$(grep -c "^| viejo " "$T")" = 1 ]'
mira "conserva el texto de fuera de la tabla" 'grep -q "Texto de cabecera." "$T" && grep -q "Texto de después." "$T"'

cp "$T" "$TMP/tras1"
python3 "$SCRIPT" --repo "$R" > "$TMP/o2"; c2=$?
mira "tras --apply, comprobar sale 0" '[ $c2 -eq 0 ]'
python3 "$SCRIPT" --repo "$R" --apply > /dev/null
mira "segunda pasada no cambia nada" 'cmp -s "$T" "$TMP/tras1"'

mira "el índice real del repo cuadra" 'python3 "$SCRIPT" > /dev/null'

echo "$((casos-fallos))/$casos"
[ $fallos -eq 0 ]
