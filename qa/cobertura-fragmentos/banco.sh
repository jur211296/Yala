#!/bin/bash
# Banco de los fragmentos de cobertura y de su freno (2026-12-16, YAL-523). Sin red ni simulador, en repos
# desechables. Lo corre `qa/cobertura-test.sh`, que está en el paso 5 de /gate. El que importa es «dos ramas»:
# dos PR de la misma área, desde la misma base, se juntan con `git merge` sin conflicto.
set -u
export LC_ALL=C
# En el CI el freno lee estas variables: aquí cada caso pone las suyas.
unset GITHUB_EVENT_NAME GITHUB_EVENT_PATH GITHUB_BASE_REF GITHUB_HEAD_REF GITHUB_ACTIONS BASE_RAMA COBERTURA_AHORA
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
QA="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }
g() { git -C "$R" "$@"; }
area() { printf '{\n  "area": "%s",\n  "codeGlobs": [\n    "Yala/A.swift"\n  ],\n  "scenarioIDs": [\n    "uno"\n  ],\n  "classification": "%s",\n  "coverage": "%s",\n  "lastVerified": "2026-12-01"\n}\n' "$1" "$2" "$3" > "$R/qa/coverage/$1.json"; }
frag() { mkdir -p "$R/qa/coverage/$1"; printf '{\n  "scenarioIDs": [\n    "%s"\n  ],\n  "coverage": "%s",\n  "lastVerified": "%s"\n}\n' "$2" "$3" "$4" > "$R/qa/coverage/$1/$2.json"; }
val() { (cd "$R" && python3 qa/validate-coverage.py > "$T/sal" 2>&1; echo $?); }
dice() { grep -c -- "$1" "$T/sal"; }
campo() { (cd "$R" && python3 -c "import sys; sys.path.insert(0,'qa'); import cobertura as c; print({a['area']:a for a in c.cargar()['areas']}['$1'].get('$2'))"); }
huella() { (cd "$R" && python3 qa/cobertura.py huella "$@"); }
edita() { python3 -c "
import json,sys; p=sys.argv[1]; d=json.load(open(p))
$2
open(p,'w').write(json.dumps(d, ensure_ascii=False, indent=2)+'\n')" "$R/qa/coverage/$1.json"; }

R="$T/r"; mkdir -p "$R/qa/coverage" "$R/qa/scripts" "$R/Yala"
cp "$QA/cobertura.py" "$QA/validate-coverage.py" "$R/qa/"; cp "$QA/scripts/base-de-la-rama.sh" "$R/qa/scripts/"
printf '__pycache__/\n' > "$R/.gitignore"; echo x > "$R/Yala/A.swift"; echo x > "$R/Yala/B.swift"
printf '{"_meta": {"backlogBaseline": 0}}\n' > "$R/qa/coverage/_meta.json"
area alfa agentic "device-qa | lo de siempre"; area zeta deterministic "xcuitest:YalaUITests/Z"
git init -q -b 2.4 "$R"; g add -A; g commit -qm base

echo "── fragmentos: cómo se suman"
crudo="$(cd "$R" && python3 -c "import sys; sys.path.insert(0,'qa'); import cobertura as c; print(c.huella(c.cargar(fragmentos=False)))")"
caso "un área sin fragmentos da lo mismo que su archivo" "$(huella)" "$crudo"
caso "…y el validador en verde" "$(val)" 0
frag alfa dos "unit:B" 2026-12-09; frag alfa cinco "unit:C" 2026-12-05
caso "dos fragmentos: los escenarios se unen, por nombre" "$(campo alfa scenarioIDs)" "['uno', 'cinco', 'dos']"
caso "…los textos se juntan con ||" "$(campo alfa coverage)" "device-qa | lo de siempre || unit:C || unit:B"
caso "…y manda la fecha más nueva" "$(campo alfa lastVerified)" 2026-12-09
caso "…sin tocar las demás áreas" "$(campo zeta coverage)" "xcuitest:YalaUITests/Z"
caso "…en verde" "$(val) $(dice 'Fragmentos: 2 en 1 area')" "0 1"
g add -A; g commit -qm frags
caso "la vista de un commit = la del disco" "$(huella --ref HEAD)" "$(huella)"
printf '{"scenarioIDs": ["uno"], "codeGlobs": ["Yala/B.swift", "Yala/A.swift"], "coverage": ""}\n' > "$R/qa/coverage/alfa/solo-glob.json"
caso "globs sin repetidos, y un coverage vacío no ensucia el texto" "$(campo alfa codeGlobs) $(campo alfa coverage | grep -c '|| *$')" "['Yala/A.swift', 'Yala/B.swift'] 0"
caso "…solo avisa de lo que falta" "$(val) $(dice 'solo-glob.json: sin coverage ni lastVerified')" "0 1"
printf '{"scenarioIDs": ["uno"], "codeGlobs": ["Yala/B.swift"], "quitaCodeGlobs": ["Yala/A.swift"], "coverage": ""}\n' > "$R/qa/coverage/alfa/solo-glob.json"
caso "quitaCodeGlobs retira un glob movido sin editar el área" "$(campo alfa codeGlobs)" "['Yala/B.swift']"
rm "$R/qa/coverage/alfa/solo-glob.json"
area nada deterministic none; frag nada test "xcuitest:YalaUITests/N" 2026-12-09
caso "un área «none» queda cubierta por el fragmento que trae su prueba" "$(val) $(campo nada coverage)" "0 xcuitest:YalaUITests/N"
rm -r "$R/qa/coverage/nada" "$R/qa/coverage/nada.json"

echo "── fragmentos: lo roto falla"
roto() { caso "$1" "$(val) $([ "$(dice "$2")" -gt 0 ] && echo lo-dice)" "1 lo-dice"; g clean -qfd; }
echo '{"scenarioIDs": ["x"],' > "$R/qa/coverage/alfa/x.json"; roto "JSON inválido" "JSON inválido en qa/coverage/alfa/x.json"
frag fantasma x "unit:X" 2026-12-09; roto "un área que no existe" "el área 'fantasma' no existe"
echo '{"coverage": "x"}' > "$R/qa/coverage/alfa/x.json"; roto "sin scenarioIDs" "falta scenarioIDs"
echo '{"scenarioIDs": ["x"]}' > "$R/qa/coverage/alfa/x.json"; roto "sin coverage" "falta coverage"
echo '{"scenarioIDs": ["x"], "coverage": "x", "classification": "manual"}' > "$R/qa/coverage/alfa/x.json"; roto "un campo que no es de fragmento" "campo desconocido 'classification'"
frag alfa x "x" "9 de diciembre"; roto "una fecha que no se puede comparar" "no es AAAA-MM-DD"
mkdir -p "$R/qa/coverage/alfa/mas"; echo '{}' > "$R/qa/coverage/alfa/mas/x.json"; roto "una carpeta de más" "un fragmento va en"
caso "y sin lo roto vuelve al verde" "$(val)" 0

echo "── dos ramas de la misma área, desde la misma base"
choca() { g merge -q --no-edit "$1" >/dev/null 2>&1; echo $?; }
for n in a b; do g checkout -q -b "pr-$n" 2.4; frag alfa "pr-$n" "unit:PR$n" 2026-12-1$([ $n = a ] && echo 1 || echo 2); g add -A; g commit -qm "pr $n"; done
g checkout -q -b junta 2.4
caso "git merge junta los dos fragmentos SIN conflicto" "$(choca pr-a) $(choca pr-b) $(g status --porcelain | wc -l | tr -d ' ')" "0 0 0"
caso "…y el área trae lo de los dos" "$(val) $(campo alfa scenarioIDs) $(campo alfa lastVerified)" "0 ['uno', 'cinco', 'dos', 'pr-a', 'pr-b'] 2026-12-12"
# El contraste: lo mismo con la forma vieja choca. Si un día dejara de chocar, este banco ya no prueba nada.
for n in a b; do g checkout -q -b "viejo-$n" 2.4; edita alfa "d['scenarioIDs'].append('v$n'); d['coverage'] += ' || unit:V$n'"; g commit -qam "viejo $n"; done
g checkout -q -b junta-vieja 2.4
caso "editando el área, como antes, el segundo choca" "$(choca viejo-a) $(choca viejo-b)" "0 1"
g merge --abort; g checkout -q 2.4

echo "── el freno en un PR (checkout superficial del merge, como el del CI)"
CI="$T/ci"; evento() { printf '{"pull_request": {"created_at": "%s"}}\n' "$1" > "$T/evento.json"; }
pr() {  # rama [rama-base [nombre-de-la-cabeza]] → corre el validador como en el job coverage-index
  local base="${2:-2.4}" cab="${3:-encargo/$1}"
  g checkout -q --detach 2.4; g merge -q --no-ff --no-edit "$1" >/dev/null; g branch -qf merge-ref HEAD; g checkout -q 2.4
  rm -rf "$CI"; git clone -q --depth=1 -b merge-ref "file://$R" "$CI"
  (cd "$CI" && GITHUB_EVENT_NAME=pull_request GITHUB_EVENT_PATH="$T/evento.json" GITHUB_BASE_REF="$base" GITHUB_HEAD_REF="$cab" \
     python3 qa/validate-coverage.py > "$T/sal" 2>&1; echo $?)
}
rama() { g checkout -q -b "$1" 2.4; }
listo() { g add -A; g commit -qm "$1"; g checkout -q 2.4; }
evento 2027-01-10T12:00:00Z
caso "agregar un fragmento: pasa" "$(pr pr-a) $(dice 'FRENO')" "0 0"
caso "editar la cobertura del área: FAIL" "$(pr viejo-a)" 1
caso "…y dice qué hacer" "$(dice 'Agrega un fragmento en qa/coverage/alfa/ en vez de editar alfa.json')" 1
rama solo-id; edita alfa "d['scenarioIDs'].append('x')"; listo solo-id
caso "agregar solo un escenario al área: FAIL" "$(pr solo-id) $(dice 'agrega scenarioIDs\. ')" "1 1"
rama nueva; area beta manual "manual"; listo nueva
caso "crear un área nueva: pasa" "$(pr nueva) $(dice FRENO)" "0 0"
rama fecha; edita alfa "d['lastVerified'] = '2026-12-20'"; listo fecha
caso "mover solo la fecha o un glob del área: pasa" "$(pr fecha) $(dice FRENO)" "0 0"
rama clase; edita alfa "d['classification'] = 'deterministic'; d['coverage'] = 'xcuitest:YalaUITests/A | ' + d['coverage']"; listo clase
caso "reclasificar un área: pasa (un fragmento no puede decirlo)" "$(pr clase) $(dice FRENO)" "0 0"
caso "publicar en 1.0 y los PR cierre/…: no aplica" "$(pr viejo-a 1.0) $(pr viejo-a 2.4 cierre/1-0-en-2-4) $(dice FRENO)" "0 0 0"
g checkout -q 2.4; edita zeta "d['coverage'] += ' || directo'"; g commit -qam "directo en la base"
caso "lo que cambió la base no cuenta como del PR" "$(pr pr-a) $(dice FRENO)" "0 0"
evento 2026-12-16T12:00:00Z
caso "un PR abierto antes del freno: solo avisa" "$(pr viejo-a) $(dice 'WARN  FRENO')" "0 1"

caso "si no puede leer la base, lo dice (no pasa callado ni traba)" "$(g checkout -q --detach 2.4; g merge -q --no-ff --no-edit viejo-a; g branch -qf merge-ref; g checkout -q 2.4; rm -rf "$CI"; git clone -q --depth=1 -b merge-ref "file://$R" "$CI"; git -C "$CI" remote set-url origin "$T/no-existe"; cd "$CI"; GITHUB_EVENT_NAME=pull_request GITHUB_BASE_REF=2.4 python3 qa/validate-coverage.py > "$T/sal" 2>&1; echo $?) $(dice 'FRENO sin medir')" "0 1"

echo "── el freno en local, antes de subir"
g clone -q --bare "$R" "$T/o.git" 2>/dev/null || git clone -q --bare "$R" "$T/o.git"
g remote add origin "$T/o.git"; g fetch -q origin 2.4:refs/remotes/origin/2.4
PRINCIPAL="$R"; g worktree add -q -b encargo/x "$T/w" 2.4; R="$T/w"
export COBERTURA_AHORA=2027-01-10T12:00:00Z
frag alfa local "unit:L" 2027-01-10; caso "en un worktree, un fragmento: pasa" "$(val) $(dice FRENO)" "0 0"
edita alfa "d['coverage'] += ' || unit:L'"; caso "en un worktree, editar el área: FAIL antes de commitear" "$(val) $(dice 'FAIL  FRENO')" "1 1"
COBERTURA_AHORA=2026-12-17T12:00:00Z; caso "…antes de la fecha, solo avisa" "$(val) $(dice 'WARN  FRENO')" "0 1"
COBERTURA_AHORA=2027-01-10T12:00:00Z; g add -A; GIT_AUTHOR_DATE=2026-12-17T12:00:00Z g commit -qm vieja
caso "…y lo commiteado antes de la fecha, también" "$(val) $(dice 'WARN  FRENO')" "0 1"
R="$PRINCIPAL"; edita alfa "d['coverage'] += ' || unit:P'"
caso "en el árbol principal (commit directo): solo avisa" "$(val) $(dice 'WARN  FRENO')" "0 1"

[ "$fallos" = 0 ] && echo "✅ cobertura-fragmentos: todo en verde" || echo "❌ cobertura-fragmentos: $fallos caso(s) en rojo"
exit $((fallos > 0))
