#!/bin/bash
# Banco de qa/scripts/guion-tanda-check.py. Repos de juguete bajo TMPDIR; no toca el real.
#   bash qa/scripts/guion-tanda-check-test.sh
set -u
AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$AQUI/guion-tanda-check.py"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fallos=0; n=0

repo() {  # repo <nombre> <ids en qa> <ids en done> <texto del guion>
  local r="$TMP/$1"; mkdir -p "$r/tickets/qa" "$r/tickets/done" "$r/qa"
  for t in $2; do echo "x" > "$r/tickets/qa/$t.md"; done
  for t in $3; do echo "x" > "$r/tickets/done/$t.md"; done
  printf '%s\n' "$4" > "$r/qa/guion-tanda.md"
  echo "$r"
}
caso() {  # caso <nombre> <exit esperado> <exit real> [condición extra 0/1]
  n=$((n+1))
  if [ "$2" = "$3" ] && [ "${4:-0}" = 0 ]; then echo "  ok  $1"
  else echo "  ROJO $1 (exit esperado $2, salió $3; extra ${4:-0})"; fallos=$((fallos+1)); fi
}

# 1. Cuadra: todos los de qa nombrados, nada de done.
r=$(repo cuadra "aa-uno bb-dos" "cc-tres" $'# Guion\n| A1 | `aa-uno` |\n| A2 | `bb-dos` |')
python3 -I "$CHECK" --raiz "$r" >/dev/null; caso "cuadra → 0" 0 $?

# 2. Uno de qa sin nombrar → 1 y lo lista.
r=$(repo fuera "aa-uno bb-dos" "" $'# Guion\n`aa-uno`')
out=$(python3 -I "$CHECK" --raiz "$r"); e=$?
echo "$out" | grep -q -- "- bb-dos"; caso "fuera → 1 y lo nombra" 1 $e $?

# 3. Nombra uno que ya está en done → sobra, exit 1.
r=$(repo sobra "aa-uno" "cc-tres" $'# Guion\n`aa-uno` `cc-tres`')
out=$(python3 -I "$CHECK" --raiz "$r"); e=$?
echo "$out" | grep -q "SOBRAN (1)"; caso "sobra se informa, no falla → 0" 0 $e $?

# 4. Un nombre entre comillas que no es ticket (comando, encargo) no cuenta como sobra.
r=$(repo ajeno "aa-uno" "" $'# Guion\n`aa-uno` `sim-lock-sh` `2026-10-04-barrido`')
python3 -I "$CHECK" --raiz "$r" >/dev/null; caso "id ajeno no es sobra → 0" 0 $?

# 5. --escribir crea el bloque bajo el título y nombra el de fuera.
r=$(repo escribe "aa-uno bb-dos" "" $'# Guion\n\ncuerpo `aa-uno`')
python3 -I "$CHECK" --raiz "$r" --escribir >/dev/null; e=$?
sed -n 2,4p "$r/qa/guion-tanda.md" | grep -q "guion-check:inicio" && grep -q '> - `bb-dos`' "$r/qa/guion-tanda.md"
caso "--escribir crea el bloque" 1 $e $?

# 6. El bloque NO cuenta como montaje: tras escribirlo, bb-dos sigue fuera (control negativo
#    del recorte: sin él, el aviso se «arreglaría» a sí mismo en la segunda pasada).
python3 -I "$CHECK" --raiz "$r" >/dev/null; caso "el aviso no cuenta como montaje" 1 $?

# 7. Reescribir es idempotente (un solo bloque) y, cuadrado, dice que cuadra.
printf '\n`bb-dos`\n' >> "$r/qa/guion-tanda.md"
python3 -I "$CHECK" --raiz "$r" --escribir >/dev/null; e=$?
c=$(grep -c "guion-check:inicio" "$r/qa/guion-tanda.md"); grep -q "Nada fuera" "$r/qa/guion-tanda.md"
caso "reescribe un solo bloque y cuadra" 0 $e $(( $? + (c != 1) ))

# 8. Sin guion → 2.
r=$(repo singuion "aa-uno" "" "x"); rm "$r/qa/guion-tanda.md"
python3 -I "$CHECK" --raiz "$r" >/dev/null 2>&1; caso "sin guion → 2" 2 $?

# 9. Argumento desconocido → 2.
python3 -I "$CHECK" --nada >/dev/null 2>&1; caso "argumento desconocido → 2" 2 $?

# 10. Tablero, con la forma del JSON de Linear: la card nombrada cuenta; la de fuera sale; ni Lola ni backlog.
r=$(repo tablero "aa-uno" "" $'# Tanda\n`aa-uno` · [YAL-406](https://linear.app/yala-pe/issue/YAL-406/x)')
cat > "$TMP/cards.json" <<'J'
[{"id":"YAL-406","titulo":"Nombrada","estado":"QA","delegado":"frank","asignado":null},
 {"id":"YAL-40","titulo":"Prefijo de otra","estado":"QA","delegado":"frank","asignado":"jurgen"},
 {"id":"YAL-900","titulo":"De Lola","estado":"QA","delegado":"lola","asignado":null},
 {"id":"YAL-901","titulo":"En backlog","estado":"Backlog","delegado":"frank","asignado":null}]
J
out=$(python3 -I "$CHECK" --raiz "$r" --tablero-json "$TMP/cards.json"); e=$?
echo "$out" | grep -q -- "- YAL-40$" && echo "$out" | grep -q "tablero en QA (Yala, sin Lola): 2" \
  && ! echo "$out" | grep -q -- "- YAL-406\|YAL-900\|YAL-901"
caso "tablero: cuenta las de QA y saca la que no está → 1" 1 $e $?

# 11. Varios guiones: basta con salir en uno; el aviso va al primero.
mkdir -p "$r/docs"; printf '# Vieja\nYAL-40 se queda\n' > "$r/docs/vieja.md"
python3 -I "$CHECK" --raiz "$r" --tablero-json "$TMP/cards.json" --guion qa/guion-tanda.md --guion docs/vieja.md --escribir >/dev/null; e=$?
grep -q "Nada fuera" "$r/qa/guion-tanda.md" && ! grep -q "guion-check" "$r/docs/vieja.md"
caso "varios guiones: unión, y aviso en el primero" 0 $e $?

# 12. Tablero ilegible → 2 (fail-closed: «nada fuera» sin mirar sería el silencio de siempre).
echo "no es json" > "$TMP/roto.json"
python3 -I "$CHECK" --raiz "$r" --tablero-json "$TMP/roto.json" >/dev/null 2>&1; caso "tablero ilegible → 2" 2 $?

# 13. La forma del tablero viejo (`column`, sin `estado`) → 2, no «0 cards» (YAL-669).
echo '[{"id":"tablero-algo-k2up","column":"in qa","assignee":"frank"}]' > "$TMP/viejo.json"
python3 -I "$CHECK" --raiz "$r" --tablero-json "$TMP/viejo.json" >/dev/null 2>&1; caso "JSON con otra forma → 2" 2 $?

# 14-18. `--tablero` en vivo, con un `tablero` de mentira delante en el PATH (aquí no hay red).
#   QA_JSON = lo que contesta con `--estado qa` · TODO_JSON = lo que contesta sin filtro · SALE = su exit.
mkdir -p "$TMP/bin"
cat > "$TMP/bin/tablero" <<'T'
#!/bin/bash
[ "${SALE:-0}" = 0 ] || { echo "sin red" >&2; exit "$SALE"; }
case " $* " in *" --estado qa "*) echo "$QA_JSON" ;; *) echo "$TODO_JSON" ;; esac
T
chmod +x "$TMP/bin/tablero"
vivo() { PATH="$TMP/bin:$PATH" python3 -I "$CHECK" --raiz "$r" --tablero 2>&1; }

export QA_JSON='[{"id":"YAL-406","estado":"QA","delegado":"frank"},{"id":"YAL-777","estado":"QA","delegado":"frank"}]' TODO_JSON='[]'
out=$(vivo); e=$?
echo "$out" | grep -q "tablero en QA (Yala, sin Lola): 2" && echo "$out" | grep -q -- "- YAL-777"
caso "en vivo: cuenta las de QA; una fuera → 1" 1 $e $?

export QA_JSON='[{"id":"YAL-406","estado":"QA","delegado":"frank"}]'
vivo >/dev/null; caso "en vivo: todas en el guion → 0" 0 $?

export QA_JSON='[]' TODO_JSON='[]'
out=$(vivo); e=$?; ! echo "$out" | grep -q "OK nada"
caso "en vivo: vacía y el proyecto también → 2" 2 $e $?

export TODO_JSON='[{"id":"YAL-1","estado":"Backlog","delegado":"frank"}]'
vivo >/dev/null; caso "en vivo: vacía de verdad (hay cards, ninguna en QA) → 0" 0 $?

SALE=1 vivo >/dev/null; caso 'en vivo: «tablero» falla → 2' 2 $?

echo "guion-tanda-check: $((n-fallos))/$n"
[ "$fallos" -eq 0 ]
