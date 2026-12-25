#!/usr/bin/env bash
# Banco de qa/scripts/stop-subir-rama.sh: un remoto de mentira en un directorio temporal y un `gh` falso. No toca GitHub.
#
#   bash qa/scripts/stop-subir-rama-test.sh
set -uo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$AQUI/stop-subir-rama.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }

# El `gh` falso devuelve $T/prs.json pasado por el mismo --jq que pide el script, o falla si no existe.
cat > "$T/gh" <<'FAKE'
#!/usr/bin/env bash
D="$(dirname "$0")"; echo "$*" >> "$D/gh.log"
[ -f "$D/prs.json" ] || { echo "HTTP 502" >&2; exit 1; }
while [ $# -gt 0 ]; do [ "$1" = --jq ] && { jq -r "$2" "$D/prs.json"; exit; }; shift; done
FAKE
chmod +x "$T/gh"
# Los hooks de git de la máquina no pintan nada en estos repos de mentira.
export GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_SYSTEM=/dev/null
printf '[user]\n\tname = banco\n\temail = banco@example.com\n[init]\n\tdefaultBranch = 2.4\n' > "$T/gitconfig"
git init -q --bare "$T/remoto.git"
git clone -q "$T/remoto.git" "$T/r" 2>/dev/null
cd "$T/r" || exit 1
git commit -q --allow-empty -m base && git push -q origin 2.4
# Como las de `lanzar-sesion`: la rama nace siguiendo a origin/2.4.
git checkout -q -b encargo/x origin/2.4
corre() { : > "$T/gh.log"; GH="$T/gh" bash "$SCRIPT" > "$T/salida" 2>&1; }
remota() { git ls-remote --heads origin encargo/x | cut -f1; }

corre; caso "sin commits pendientes: ni pregunta" "$? $(wc -l < "$T/gh.log" | tr -d ' ')" "0 0"

git commit -q --allow-empty -m uno; echo '[]' > "$T/prs.json"
corre; caso "rama nueva sin PR: se guarda en GitHub" "$? $(remota)" "0 $(git rev-parse HEAD)"
caso "  y pregunta por el nombre de la rama" "$(grep -c -- '--head encargo/x' "$T/gh.log")" 1

corre; caso "ya subida, aunque siga a origin/2.4: ni pregunta ni avisa" "$? $(wc -l < "$T/gh.log" | tr -d ' ') $(cat "$T/salida")" "0 0 "

git commit -q --allow-empty -m dos; antes="$(remota)"
echo '[{"number": 7, "autoMergeRequest": {"mergeMethod": "MERGE"}, "isCrossRepository": false}]' > "$T/prs.json"
corre; caso "PR en auto-merge: no se sube" "$? $(remota)" "0 $antes"
caso "  y lo dice en pantalla" "$(jq -r .systemMessage "$T/salida" | grep -c 'PR 7 está en auto-merge')" 1

rm "$T/prs.json"
corre; caso "GitHub no contesta: no se sube" "$? $(remota)" "0 $antes"
caso "  y lo dice en pantalla" "$(jq -r .systemMessage "$T/salida" | grep -c 'GitHub no dijo')" 1

echo '[{"number": 8, "autoMergeRequest": {"mergeMethod": "MERGE"}, "isCrossRepository": true}]' > "$T/prs.json"
corre; caso "el auto-merge es de un fork con el mismo nombre: se sube" "$(remota)" "$(git rev-parse HEAD)"

git commit -q --allow-empty -m tres
echo '[{"number": 7, "autoMergeRequest": null, "isCrossRepository": false}]' > "$T/prs.json"
corre; caso "PR abierto sin auto-merge: se sube, como antes" "$(remota)" "$(git rev-parse HEAD)"

git checkout -q --detach; git commit -q --allow-empty -m suelto
corre; caso "HEAD suelto: nada, y sale 0" "$? $(cat "$T/salida")" "0 "

caso "settings.json llama a este script" \
  "$(jq -r '.hooks.Stop[].hooks[].command' "$AQUI/../../.claude/settings.json" | grep -c 'qa/scripts/stop-subir-rama.sh')" 1
caso "y ningún hook sube por su cuenta" \
  "$(jq -r '.hooks[][].hooks[].command' "$AQUI/../../.claude/settings.json" | grep -c 'git push')" 0

if [ "$fallos" = 0 ]; then echo "✅ stop-subir-rama: todo en verde"; else echo "❌ stop-subir-rama: $fallos caso(s) en rojo"; exit 1; fi
