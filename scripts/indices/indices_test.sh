#!/bin/bash
# Banco de los índices generados (2026-12-04): el índice de memoria (scripts/indice_memoria.py), el punto
# único (scripts/indices/generar.py) y la promesa entera: dos ramas que añaden a la vez un ticket, un área de
# cobertura y una nota de memoria se fusionan SIN merge drivers. Y que regenerar el índice de docs/DECISIONS.md no mueva
# las líneas que ya están (scripts/indexar_doc.py). Sin red ni simulador; corre en /gate (paso 5).
set -u
export LC_ALL=C
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }
nota() {  # $1 archivo, $2 sección (vacía = sin metadata.indice)
  { printf -- '---\nname: %s\ndescription: la nota %s\nmetadata:\n  type: feedback\n' "${1%.md}" "${1%.md}"
    [ -n "$2" ] && printf '  indice: %s\n' "$2"; printf -- '---\n\ncuerpo\n'; } > "$M/$1"
}
area() { printf '{\n  "area": "%s",\n  "codeGlobs": ["Yala/A.swift"],\n  "scenarioIDs": ["1"],\n  "classification": "manual",\n  "coverage": "manual",\n  "lastVerified": "2026-12-04"\n}\n' "$1" > "qa/coverage/$1.json"; }
G() { python3 scripts/indices/generar.py "$@" --repo "$PWD"; }

R="$T/repo"; M="$R/.claude/agent-memory/frank"
mkdir -p "$R/scripts/indices" "$R/qa/coverage" "$R/tickets/backlog" "$R/tickets/done" "$M" "$R/docs" "$R/Yala"
cp "$RAIZ/scripts/indice_tickets.py" "$RAIZ/scripts/indice_memoria.py" "$R/scripts/"
cp "$RAIZ/scripts/indices/generar.py" "$R/scripts/indices/"; cp "$RAIZ/qa/cobertura.py" "$RAIZ/qa/validate-coverage.py" "$R/qa/"
cd "$R" && git init -q -b base . && git config user.email t@t && git config user.name t
echo x > Yala/A.swift; echo '/docs/TICKETS-INDEX.md' > .gitignore
printf '{"_meta": {"backlogBaseline": 0}}\n' > qa/coverage/_meta.json
for a in a-uno m-medio z-ultimo; do area "$a"; done
for t in backlog/t-uno done/t-dos; do echo x > "tickets/$t.md"; done
for n in feedback_a feedback_m feedback_z; do nota "$n.md" raiz; done
nota reference_x.md entorno

echo "── índice de memoria"
G escribir >/dev/null
caso "verificar --arbol tras escribir" "$(G verificar --arbol >/dev/null; echo $?)" 0
caso "MEMORY.md lista las notas raíz por nombre" "$(grep -o '](feedback_[a-z]*\.md)' "$M/MEMORY.md" | tr -d '\n')" "](feedback_a.md)](feedback_m.md)](feedback_z.md)"
caso "el subíndice de entorno tiene su nota" "$(grep -c 'reference_x.md' "$M/indice_entorno.md")" 1
caso "los cinco subíndices fijos, aunque estén vacíos (sin altas ni bajas de archivos)" "$(ls "$M" | grep -c '^indice_')" 5
caso "MEMORY.md enlaza el subíndice" "$(grep -c '](indice_entorno.md)' "$M/MEMORY.md")" 1
antes="$(cat "$M"/*.md | shasum)"; G escribir >/dev/null
caso "idempotente" "$(cat "$M"/*.md | shasum)" "$antes"
git add -A && git commit -qm base
caso "verificar sin --arbol mira HEAD" "$(G verificar >/dev/null; echo $?)" 0

# Lo que pide Claude Code a cada agente: escribir la nota y su línea a mano en MEMORY.md.
nota feedback_nueva.md ""
printf -- '- [Mi título](feedback_nueva.md) — gancho a mano\n' >> "$M/MEMORY.md"
caso "una línea a mano deja el árbol «viejo»" "$(G verificar --arbol >/dev/null; echo $?)" 1
caso "…pero HEAD sigue cuadrando (es trabajo en curso)" "$(G verificar >/dev/null; echo $?)" 0
G escribir >/dev/null
caso "escribir absorbe: la nota recibe su sección" "$(grep -c '^  indice: raiz$' "$M/feedback_nueva.md")" 1
caso "…y el título de la línea" "$(grep -c '^  titulo: "Mi título"$' "$M/feedback_nueva.md")" 1
caso "la línea queda generada, en su sitio" "$(grep -n 'feedback_' "$M/MEMORY.md" | grep -o '](feedback_[a-z]*' | tr -d '\n')" "](feedback_a](feedback_m](feedback_nueva](feedback_z"
caso "sin el gancho a mano" "$(grep -c 'gancho a mano' "$M/MEMORY.md")" 0
nota feedback_huerfana.md ""
G escribir >/dev/null
caso "nota sin línea ni sección → sin clasificar" "$(grep -c 'feedback_huerfana.md' "$M/indice_sin_clasificar.md")" 1
rm "$M/feedback_huerfana.md"; G escribir >/dev/null
caso "…y el subíndice vacío desaparece" "$([ -e "$M/indice_sin_clasificar.md" ] && echo sigue || echo fuera)" fuera
# Una viñeta sin nota (sin enlace, con #ancla o a una nota que no existe) no se borra en silencio.
cp "$M/MEMORY.md" "$M/.antes"; printf -- '- [Otra](no_existe.md) — x\n- Jürgen quiere X siempre\n- [Ancla](feedback_a.md#uno) — y\n' >> "$M/MEMORY.md"
caso "una viñeta sin enlace válido hace fallar escribir…" "$(python3 "$R/scripts/indice_memoria.py" --repo "$R" --apply 2>&1 | grep -c '^  MEMORY.md: ')" 2
caso "…y no toca MEMORY.md" "$(tail -1 "$M/MEMORY.md")" "- [Ancla](feedback_a.md#uno) — y"
sed '$d' "$M/MEMORY.md" | sed '$d' > "$M/.sin"; mv "$M/.sin" "$M/MEMORY.md"   # quita las dos que bloquean
caso "una línea a una nota que no existe se quita con aviso" "$(python3 "$R/scripts/indice_memoria.py" --repo "$R" --apply 2>&1 | grep -c 'nota no existe')$(grep -c no_existe "$M/MEMORY.md")" "10"
mv "$M/.antes" "$M/MEMORY.md"
git add -A && git commit -qm nueva

echo "── dos ramas a la vez, sin merge drivers"
git branch -q pr-a && git branch -q pr-b
git checkout -q pr-a; echo x > tickets/backlog/t-pr-a.md; area b-pr-a; nota feedback_b_pr_a.md raiz; G escribir >/dev/null
git add -A && git commit -qm a
git checkout -q pr-b; echo x > tickets/backlog/t-pr-b.md; area y-pr-b; nota feedback_y_pr_b.md raiz; G escribir >/dev/null
git add -A && git commit -qm b
caso "git merge-tree pr-a pr-b sale limpio" "$(git -c core.attributesFile=/dev/null merge-tree --write-tree pr-a pr-b >/dev/null; echo $?)" 0
git checkout -q pr-a && git -c core.attributesFile=/dev/null merge -q --no-edit pr-b >/dev/null 2>&1
caso "y el merge trae las dos de cada cosa" "$(ls tickets/backlog | tr '\n' ' ')$(ls qa/coverage | grep -c pr-)$(grep -c '_pr_' "$M/MEMORY.md")" "t-pr-a.md t-pr-b.md t-uno.md 22"
caso "el índice de memoria fusionado = el generado" "$(G verificar --arbol 2>/dev/null | grep -c memoria)" 0
G escribir --solo-ignorados >/dev/null   # lo que hace el hook post-merge
caso "tras el hook post-merge, todo cuadra" "$(G verificar --arbol >/dev/null; echo $?)" 0

echo "── índice de decisiones (scripts/indexar_doc.py): regenerar no mueve lo que ya está"
IDX="$RAIZ/scripts/indexar_doc.py"
lineas() { grep '^- `[0-9]' "$1"; }              # las líneas de entrada del índice
movidas() {  # $1 antes, $2 después: líneas comunes que cambiaron de sitio (una altera al menos dos)
  python3 -I - "$1" "$2" <<'PY'
import sys
a, b = [open(p, encoding="utf-8").read().splitlines() for p in sys.argv[1:3]]
a, b = [x for x in a if x in set(b)], [x for x in b if x in set(a)]
print(sum(1 for x, y in zip(a, b) if x != y))
PY
}
cp "$RAIZ/docs/DECISIONS.md" "$T/D.md"; lineas "$T/D.md" > "$T/antes"
python3 "$IDX" "$T/D.md" --apply >/dev/null; lineas "$T/D.md" > "$T/despues"
caso "docs/DECISIONS.md: hay líneas que comparar" "$([ "$(wc -l < "$T/antes")" -gt 100 ] && echo si)" si
caso "docs/DECISIONS.md: ninguna línea cambia de sitio" "$(movidas "$T/antes" "$T/despues")" 0
# Mismo día, temas mezclados, y un índice puesto a mano en otro orden que el del documento.
{ printf '# Decisiones\n\n'; for n in "swiftdata uno" "zz dos" "widget tres" "zz cuatro" "test cinco" "zz seis" "zz siete" "zz ocho"; do
    printf '### 2026-12-22 — %s\n\nTexto.\n\n' "$n"; done; } > "$T/S.md"
python3 "$IDX" "$T/S.md" --apply >/dev/null
caso "sin índice previo, el orden es el del documento" "$(lineas "$T/S.md" | grep -o '\[[^]]*' | tr -d '[\n' )" "swiftdata unozz doswidget treszz cuatrotest cincozz seiszz sietezz ocho"
python3 -I - "$T/S.md" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read().split("\n")
i = next(k for k, l in enumerate(s) if l.startswith("- `")); s[i], s[i + 3] = s[i + 3], s[i]
j = next(k for k, l in enumerate(s) if l.startswith("### 2026"))
open(sys.argv[1], "w", encoding="utf-8").write("\n".join(s[:j] + ["### 2026-12-22 — widget nueva", "", "Texto.", ""] + s[j:]))
PY
lineas "$T/S.md" > "$T/antes"; python3 "$IDX" "$T/S.md" --apply >/dev/null; lineas "$T/S.md" > "$T/despues"
caso "una decisión nueva de otro tema añade su línea…" "$(diff "$T/antes" "$T/despues" | grep -c '^>')" 1
caso "…y no quita ni mueve ninguna" "$(diff "$T/antes" "$T/despues" | grep -c '^<')$(movidas "$T/antes" "$T/despues")" 00
cp "$T/S.md" "$T/S2.md"; python3 "$IDX" "$T/S2.md" --apply >/dev/null
caso "idempotente" "$(cmp -s "$T/S.md" "$T/S2.md" && echo si)" si

echo "── control: el formato viejo SÍ choca"
git checkout -q base 2>/dev/null; git checkout -q -b viejo-base
printf '## Index (1)\n\n| id | status | path |\n| t-uno | backlog | tickets/backlog/t-uno.md |\n' > docs/TICKETS.md; git add -A; git commit -qm v
git checkout -q -b viejo-a; sed -i.bak 's/^## Index (1)$/## Index (2)/; s/^| id | status | path |$/&\n| t-a | backlog | tickets\/backlog\/t-a.md |/' docs/TICKETS.md; rm docs/TICKETS.md.bak; git commit -qam a
git checkout -q viejo-base; git checkout -q -b viejo-b; sed -i.bak 's/^## Index (1)$/## Index (2)/; s/^| id | status | path |$/&\n| t-b | backlog | tickets\/backlog\/t-b.md |/' docs/TICKETS.md; rm docs/TICKETS.md.bak; git commit -qam b
caso "dos filas nuevas en TICKETS.md: merge-tree en conflicto" "$(git merge-tree --write-tree viejo-a viejo-b >/dev/null; echo $?)" 1

[ "$fallos" = 0 ] && echo "✅ índices generados: todo en verde" || echo "❌ índices generados: $fallos caso(s) en rojo"
exit $((fallos > 0))
