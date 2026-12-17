#!/bin/bash
# Banco de qa/cobertura.py, el cargador común del índice de cobertura (2026-12-04). Sin red ni simulador;
# corre en /gate (paso 5). Prueba que el formato nuevo (un archivo por área) da la MISMA vista que el viejo,
# que los lectores caen al viejo si el árbol no trae el nuevo, y que el validador ve lo mismo en los dos.
set -u
export LC_ALL=C
QA="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }

viejo() {  # $1 = repo: el formato viejo, con counts guardados y desfasados a propósito
  mkdir -p "$1/qa" "$1/Yala"; cp "$QA/cobertura.py" "$QA/validate-coverage.py" "$1/qa/"; echo x > "$1/Yala/A.swift"
  cat > "$1/qa/coverage-index.json" <<'JSON'
{"_schema": {"area": "id"}, "_meta": {"backlogBaseline": 1, "agenticBacklogBaseline": 0, "counts": {"total": 99}},
 "areas": [
  {"area": "zeta", "codeGlobs": ["Yala/A.swift"], "scenarioIDs": ["1"], "classification": "deterministic", "coverage": "none", "lastVerified": "2026-12-01"},
  {"area": "alfa", "codeGlobs": ["Yala/A.swift"], "scenarioIDs": ["2"], "classification": "agentic", "coverage": "device-qa", "lastVerified": "2026-12-01", "owner": "x"}
 ]}
JSON
}
py() { python3 -c "import sys; sys.path.insert(0, '$1/qa'); import cobertura as c; $2"; }

echo "── cobertura"
viejo "$T/v"; cp -R "$T/v" "$T/n"
(cd "$T/n" && python3 qa/cobertura.py partir >/dev/null && rm qa/coverage-index.json)
caso "partir: un archivo por área + _meta" "$(ls "$T/n/qa/coverage" | tr '\n' ' ')" "_meta.json alfa.json zeta.json "
caso "_meta sin counts" "$(grep -c counts "$T/n/qa/coverage/_meta.json")" 0
caso "misma huella en los dos formatos" "$(py "$T/n" 'print(c.huella(c.cargar("'"$T/n"'")))')" "$(py "$T/v" 'print(c.huella(c.cargar("'"$T/v"'")))')"
caso "counts calculados, no los guardados" "$(py "$T/n" 'print(c.cargar("'"$T/n"'")["_meta"]["counts"]["total"])')" 2
caso "mismas áreas y campos que el viejo" "$(py "$T/n" '
import json; v=json.load(open("'"$T/v"'/qa/coverage-index.json")); n=c.cargar("'"$T/n"'")
print(sorted(map(json.dumps, v["areas"])) == sorted(map(json.dumps, n["areas"])))')" True
caso "validador: mismo veredicto y ratchet" "$(cd "$T/n" && python3 qa/validate-coverage.py | grep -E '^(Areas|RESULT)' | tr '\n' ' ')" "$(cd "$T/v" && python3 qa/validate-coverage.py | grep -E '^(Areas|RESULT)' | tr '\n' ' ')"

# Un área nueva sin XCUITest hace crecer el backlog: el ratchet la para en el formato nuevo igual que antes.
python3 -c "import sys; t=open(sys.argv[1]).read(); open(sys.argv[2],'w').write(t.replace('\"zeta\"','\"beta\"'))" "$T/n/qa/coverage/zeta.json" "$T/n/qa/coverage/beta.json"
(cd "$T/n" && python3 qa/validate-coverage.py >/dev/null); caso "ratchet: área determinista sin test → FAIL" "$?" 1
rm "$T/n/qa/coverage/beta.json"
cp "$T/n/qa/coverage/zeta.json" "$T/n/qa/coverage/copia.json"
(cd "$T/n" && python3 qa/validate-coverage.py >/dev/null); caso "un archivo cuyo area no es su nombre → FAIL" "$?" 1
rm "$T/n/qa/coverage/copia.json"
cp "$T/v/qa/coverage-index.json" "$T/n/qa/"
(cd "$T/n" && python3 qa/validate-coverage.py | grep -c 'volvió junto a' | tr -d '\n'; python3 qa/validate-coverage.py >/dev/null; echo " $?") > "$T/r"
caso "el archivo viejo resucitado junto al nuevo → FAIL" "$(cat "$T/r")" "1 1"
rm "$T/n/qa/coverage-index.json"

# Lectura de un commit sin extraerlo (lo usan el selector de interfaz y la huella de origin).
(cd "$T/n" && git init -q -b main . && git add -A && git -c user.email=t@t -c user.name=t commit -qm base)
caso "DeRef: la vista del commit = la del disco" "$(py "$T/n" 'print(c.huella(c.cargar(lector=c.DeRef("HEAD", "'"$T/n"'"))))')" "$(py "$T/n" 'print(c.huella(c.cargar("'"$T/n"'")))')"
(cd "$T/v" && git init -q -b main . && git add -A && git -c user.email=t@t -c user.name=t commit -qm base)
caso "DeRef sobre un commit del formato viejo: cae al viejo" "$(py "$T/n" 'print(c.formato(c.DeRef("HEAD", "'"$T/v"'")))')" viejo

# El selector de interfaz lee las áreas por el cargador, en los dos formatos.
mkdir -p "$T/n/qa/scripts" "$T/v/qa/scripts"
for r in n v; do cp "$QA/scripts/interfaz-de-lo-tocado.py" "$T/$r/qa/scripts/"; done
sel() { python3 -c "
import importlib.util, sys
s = importlib.util.spec_from_file_location('i', '$1/qa/scripts/interfaz-de-lo-tocado.py'); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
class A(m.Arbol):
    def __init__(self, l): self.lector = l
a = A(m.Disco('$1')); print(sorted(x['area'] for x in a._indice()))"; }
caso "interfaz-de-lo-tocado: mismas áreas en los dos formatos" "$(sel "$T/n")" "$(sel "$T/v")"

# …y ve lo que aporta un fragmento: sus globs deciden qué pruebas de interfaz corren.
mkdir "$T/n/qa/coverage/zeta"; echo '{"scenarioIDs": ["f"], "codeGlobs": ["Yala/Nuevo.swift"], "coverage": "xcuitest:YalaUITests/Nueva"}' > "$T/n/qa/coverage/zeta/f.json"
caso "interfaz-de-lo-tocado: ve los globs de un fragmento" "$(python3 -c "
import importlib.util
s = importlib.util.spec_from_file_location('i', '$T/n/qa/scripts/interfaz-de-lo-tocado.py'); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
a = object.__new__(m.Arbol); a.lector = m.Disco('$T/n'); print([x['codeGlobs'] for x in a._indice() if x['area'] == 'zeta'])")" "[['Yala/A.swift', 'Yala/Nuevo.swift']]"
rm -r "$T/n/qa/coverage/zeta"

# Un PR viejo (archivo único) se porta al nuevo con `importar`, a tres vías.
python3 - "$T/v/qa/coverage-index.json" "$T/suyo.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
d["areas"][0]["lastVerified"] = "2026-12-09"          # tocó zeta
d["areas"].append(dict(d["areas"][1], area="nueva"))  # añadió una
json.dump(d, open(sys.argv[2], "w"))
PY
python3 -c "import json,sys; p=sys.argv[1]; d=json.load(open(p)); d['lastVerified']='2026-12-05'; json.dump(d, open(p,'w'))" "$T/n/qa/coverage/alfa.json"
(cd "$T/n" && python3 qa/cobertura.py importar "$T/suyo.json" --base "$T/v/qa/coverage-index.json" >/dev/null); caso "importar: sin choque" "$?" 0
caso "…aplica lo que la rama tocó" "$(py "$T/n" 'v={a["area"]:a for a in c.cargar("'"$T/n"'")["areas"]}; print(v["zeta"]["lastVerified"], "nueva" in v)')" "2026-12-09 True"
caso "…y no pisa lo que cambió otro PR" "$(py "$T/n" 'v={a["area"]:a for a in c.cargar("'"$T/n"'")["areas"]}; print(v["alfa"]["lastVerified"])')" 2026-12-05
python3 -c "import json,sys; p=sys.argv[1]; d=json.load(open(p)); d['lastVerified']='2026-12-07'; json.dump(d, open(p,'w'))" "$T/n/qa/coverage/zeta.json"
(cd "$T/n" && python3 qa/cobertura.py importar "$T/suyo.json" --base "$T/v/qa/coverage-index.json" >/dev/null); caso "importar: la misma área cambiada a los dos lados → choque" "$?" 1

# Los fragmentos por escenario y su freno tienen banco propio; se llama desde aquí para que /gate lo corra.
bash "$QA/cobertura-fragmentos/banco.sh"; caso "banco de los fragmentos (cobertura-fragmentos/banco.sh)" "$?" 0

[ "$fallos" = 0 ] && echo "✅ cobertura: todo en verde" || echo "❌ cobertura: $fallos caso(s) en rojo"
exit $((fallos > 0))
