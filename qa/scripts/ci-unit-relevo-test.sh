#!/usr/bin/env bash
# Banco de qa/scripts/ci-unit-relevo.py (2026-12-24, YAL-738). No llama a GitHub: un `gh` falso contesta lo que diga
# `jobs.json`. Lo que vigila: que nunca se dé por corrida una mitad que no corrió nadie.
set -uo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
S="$AQUI/ci-unit-relevo.py"; W="$AQUI/../../.github/workflows/qa.yml"
T="$(mktemp -d)"; export T; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ok  $1"; else echo "  MAL $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }
mkdir -p "$T/bin"
# Cada llamada consume jobs-1, jobs-2… y se queda en el último: así se ve avanzar al otro Mac.
cat > "$T/bin/gh" <<'F'
#!/usr/bin/env bash
[ ! -e "$T/caida" ] || { echo "HTTP 502" >&2; exit 1; }
n=$(( $(cat "$T/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$T/n"
[ -f "$T/jobs-$n.json" ] || n=$(ls "$T"/jobs-*.json | sed 's/.*jobs-//;s/\.json//' | sort -n | tail -1)
cat "$T/jobs-$n.json"
F
chmod +x "$T/bin/gh"
PASO="Unit tests (YalaTests pure-logic, segunda mitad)"
# job NOMBRE ESTADO CONCLUSION [PASO-ESTADO PASO-CONCLUSION] [MIN-COMPILAR]
job() { python3 - "$PASO" "$@" <<'P'
import json, sys
paso, n, e, c, pe, pc, m = (sys.argv[1:] + [""] * 7)[:7]
p = []
if m: p.append({"name": "Build for testing", "status": "completed", "conclusion": "success",
                "started_at": "2026-12-24T10:00:00Z", "completed_at": f"2026-12-24T10:{int(m):02d}:00Z"})
if pe: p.append({"name": paso, "status": pe, "conclusion": pc or None})
print(json.dumps({"jobs": [{"name": n, "status": e, "conclusion": c or None, "steps": p, "html_url": "u"}]}))
P
}
pon() { rm -f "$T"/jobs-*.json "$T/n" "$T/caida"; job "$@" > "$T/jobs-1.json"; }
corre() { : > "$T/out"; PATH="$T/bin:$PATH" GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=1 GITHUB_RUN_ATTEMPT=1 GITHUB_OUTPUT="$T/out" \
  MITAD="${MITAD:-1}" python3 "$S" "$@" > "$T/log" 2>&1; cat "$T/out"; }
A="Unit tests (ayudante)"; P="Unit tests"

echo "── libre: ¿corro yo la segunda mitad?"
pon "$A" queued "";                              caso "el ayudante sigue en cola: la corro yo" "$(corre libre)" "correr=si"
pon "$A" in_progress "" pending "";              caso "el ayudante aún compila: la corro yo" "$(corre libre)" "correr=si"
pon "$A" in_progress "" in_progress "";          caso "el ayudante ya está en ella: no" "$(corre libre)" "correr=no"
pon "$A" completed success completed success;    caso "la acabó en verde: no" "$(corre libre)" "correr=no"
pon "$A" completed success completed failure;    caso "la acabó en rojo: no, el rojo cuenta" "$(corre libre)" "correr=no"
pon "$A" completed success completed skipped;    caso "se la saltó: la corro yo" "$(corre libre)" "correr=si"
pon "$A" completed cancelled;                    caso "sin máquina: la corro yo" "$(corre libre)" "correr=si"
pon "$A" completed failure in_progress "";       caso "murió a medias: la corro yo" "$(corre libre)" "correr=si"
pon "otro" completed success;                    caso "sin ayudante (nocturna, 1.0): la corro yo" "$(corre libre)" "correr=si"
touch "$T/caida";                                caso "la API caída: la corro yo" "$(corre libre)" "correr=si"
pon "$P" in_progress "" in_progress "";          caso "el ayudante mira al principal" "$(MITAD=2 corre libre)" "correr=no"

echo "── sobra: ¿el ayudante se va sin compilar?"
export MITAD=2
pon "$P" queued "";                              caso "el principal no tiene máquina: hace falta" "$(corre sobra)" "sobra=no"
pon "$P" in_progress "" pending "";              caso "el principal compila: hace falta" "$(corre sobra)" "sobra=no"
pon "$P" in_progress "" pending "" 3;            caso "compiló en 3 min: aún llega" "$(corre sobra)" "sobra=no"
pon "$P" in_progress "" pending "" 25;           caso "compiló en 25 min y ya prueba: no llega" "$(corre sobra)" "sobra=si"
pon "$P" in_progress "" in_progress "";          caso "el principal ya está en la segunda mitad" "$(corre sobra)" "sobra=si"
pon "$P" completed success;                      caso "el principal acabó en verde" "$(corre sobra)" "sobra=si"
pon "$P" completed cancelled;                    caso "el principal se quedó sin máquina: hace falta" "$(corre sobra)" "sobra=no"
touch "$T/caida";                                caso "la API caída: hace falta" "$(corre sobra)" "sobra=no"
unset MITAD

echo "── esperar: el veredicto de lo que corrió el ayudante"
E="esperar --cada 0 --tope 2"
# shellcheck disable=SC2086
{
pon "$A" completed success completed success;    caso "verde" "$(corre $E)" "resultado=success"
pon "$A" completed success completed failure;    caso "rojo, aunque el job salga verde" "$(corre $E)" "resultado=failure"
pon "$A" completed success completed skipped;    caso "job verde que no la corrió: vacío (rojo)" "$(corre $E)" "resultado="
pon "$A" completed cancelled in_progress "";     caso "murió a medias: vacío (rojo)" "$(corre $E)" "resultado="
pon "otro" completed success;                    caso "no hay ayudante: vacío (rojo)" "$(corre $E)" "resultado="
pon "$A" in_progress "" in_progress "";          caso "no acaba: vacío (rojo) al llegar al tope" "$(corre $E)" "resultado="
pon "$A" in_progress "" in_progress ""; job "$A" in_progress "" completed success > "$T/jobs-3.json"; cp "$T/jobs-1.json" "$T/jobs-2.json"
caso "espera y lo recoge cuando acaba" "$(corre $E)" "resultado=success"
pon "$A" completed success completed success; touch "$T/caida"; caso "la API caída hasta el tope: vacío (rojo)" "$(corre $E)" "resultado="
}

echo "── los nombres son los de qa.yml"
for n in "    name: $P" "    name: $A" "      - name: $PASO"; do
  caso "«${n#"${n%%[! ]*}"}»" "$(grep -cxF -- "$n" "$W")" 1
done
caso "el paso de compilar" "$(sed -n '/^  unit:$/,/^  unit-ayudante:$/p' "$W" | grep -cxF "      - name: Build for testing")" 1
echo
[ "$fallos" = 0 ] && echo "ci-unit-relevo: todo en orden" || { echo "ci-unit-relevo: $fallos caso(s) MAL"; exit 1; }
