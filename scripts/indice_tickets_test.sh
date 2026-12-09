#!/bin/bash
# Banco de scripts/indice_tickets.py (2026-12-04). Sin red ni simulador; corre en /gate (paso 5).
set -u
export LC_ALL=C
AQUI="$(cd "$(dirname "$0")" && pwd)"
GEN="$AQUI/indice_tickets.py"
RAIZ_REAL="$(cd "$AQUI/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }

cd "$T" && git init -q -b main . && git config user.email t@t && git config user.name t
mkdir -p tickets/backlog tickets/done tickets/qa tickets/done/capturas docs
for t in backlog/b-uno backlog/2026-12-01-viejo backlog/2026-12-03-nuevo done/d-uno qa/q-uno; do echo x > "tickets/$t.md"; done
echo png > tickets/done/foto.png; echo x > tickets/done/capturas/otra.md; echo x > tickets/README.md

echo "── indice_tickets"
python3 "$GEN" --repo "$T" >/dev/null; caso "sin archivo: verificar sale 1" "$?" 1
python3 "$GEN" --repo "$T" --apply >/dev/null; caso "escribe" "$?" 0
python3 "$GEN" --repo "$T"; caso "recién escrito: verificar sale 0" "$?" 0
caso "cuenta solo .md de las carpetas de estado" "$(grep -c '^| [^i-]' docs/TICKETS-INDEX.md)" 5
caso "Index (5)" "$(grep -c '^## Index (5)$' docs/TICKETS-INDEX.md)" 1
caso "qa antes que backlog, backlog antes que done" "$(grep -o '| [a-z-]* | tickets' docs/TICKETS-INDEX.md | awk '{print $2}' | uniq | tr '\n' ' ')" "qa backlog done "
caso "id descendente dentro del estado" "$(grep '| backlog |' docs/TICKETS-INDEX.md | awk -F'|' '{gsub(/ /,"",$2); print $2}' | tr '\n' ' ')" "b-uno 2026-12-03-nuevo 2026-12-01-viejo "
antes="$(shasum < docs/TICKETS-INDEX.md)"; touch docs/TICKETS-INDEX.md
python3 "$GEN" --repo "$T" --apply >/dev/null; caso "idempotente y sin fecha: mismo contenido" "$(shasum < docs/TICKETS-INDEX.md)" "$antes"
mv tickets/backlog/b-uno.md tickets/done/b-uno.md
python3 "$GEN" --repo "$T" >/dev/null; caso "mover un ticket deja el índice viejo" "$?" 1
python3 "$GEN" --repo "$T" --apply >/dev/null
caso "y regenerar lo pone en done" "$(grep -c '| b-uno | done | tickets/done/b-uno.md |' docs/TICKETS-INDEX.md)" 1
git add tickets && git commit -qm base
caso "huella del disco = huella del commit" "$(python3 "$GEN" --repo "$T" --huella)" "$(python3 "$GEN" --repo "$T" --huella --ref HEAD)"
caso "huella = sha del archivo escrito" "$(python3 "$GEN" --repo "$T" --huella)" "$(shasum -a 256 docs/TICKETS-INDEX.md | cut -c1-12)"
echo x > tickets/qa/q-dos.md
[ "$(python3 "$GEN" --repo "$T" --huella)" != "$(python3 "$GEN" --repo "$T" --huella --ref HEAD)" ]; caso "un ticket nuevo cambia la huella" "$?" 0
caso "el índice queda en info/exclude (ramas sin la línea en .gitignore)" "$(grep -cx '/docs/TICKETS-INDEX.md' .git/info/exclude)" 1
caso "y git status no lo ve como no rastreado" "$(git status --porcelain -- docs/TICKETS-INDEX.md | wc -l | tr -d ' ')" 0
python3 "$GEN" --repo "$T" --apply >/dev/null
caso "info/exclude no se repite al regenerar" "$(grep -cx '/docs/TICKETS-INDEX.md' .git/info/exclude)" 1

python3 "$GEN" --repo "$T" --comprobar >/dev/null; caso "--comprobar: carpetas sanas sale 0" "$?" 0
cp tickets/qa/q-uno.md tickets/done/q-uno.md
python3 "$GEN" --repo "$T" --comprobar > "$T/out"; caso "--comprobar: un ticket copiado en vez de movido sale 1" "$?" 1
caso "y nombra el id y sus dos carpetas" "$(grep -c 'q-uno» está en tickets/done y tickets/qa' "$T/out")" 1
rm tickets/done/q-uno.md
python3 "$GEN" --repo "$T" --comprobar >/dev/null; caso "--comprobar: un movimiento normal sale 0" "$?" 0
caso "--comprobar no escribe el índice" "$(git status --porcelain -- docs | wc -l | tr -d ' ')" 0
python3 "$GEN" --repo "$RAIZ_REAL" --comprobar >/dev/null; caso "--comprobar sobre el árbol real sale 0" "$?" 0

[ "$fallos" = 0 ] && echo "✅ indice_tickets: todo en verde" || echo "❌ indice_tickets: $fallos caso(s) en rojo"
exit $((fallos > 0))
