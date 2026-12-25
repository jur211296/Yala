#!/usr/bin/env bash
# Banco de qa/scripts/ci-unit-relevo.py (2026-12-24, YAL-738). No llama a GitHub: un `gh` falso contesta lo que diga
# `jobs-N.json`. Lo que vigila: que nunca se dé por corrida una pieza que no corrió nadie, y que baste con un Mac.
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
# estado N JOB… ; JOB = «cual:estado:conclusion[:pieza=x …]», cual u|a|o (unit, ayudante, otro). Pieza b, 1, 2 o c, y x:
# v verde, r rojo, s saltada, k cancelada, m corriendo, p pendiente; en b, un número = verde en esos minutos.
estado() { python3 - "$@" > "$T/jobs-$1.json" <<'PY'
import json, sys
N = {"u": "Unit tests", "a": "Unit tests (ayudante)", "o": "tests"}
P = {"b": "Build for testing", "1": "Unit tests (YalaTests pure-logic, primera mitad)",
     "2": "Unit tests (YalaTests pure-logic, segunda mitad)", "c": "Unit tests (YalaTests context-based)"}
C = {"v": "success", "r": "failure", "s": "skipped", "k": "cancelled"}
out = []
for j in sys.argv[2:]:
    cual, est, con, *piezas = j.split(":")
    pasos = []
    for x in (piezas[0].split() if piezas else []):
        k, v = x.split("=")
        p = {"name": P[k], "status": {"m": "in_progress", "p": "pending"}.get(v, "completed"), "conclusion": C.get(v)}
        if v.isdigit():
            p.update(conclusion="success", started_at="2026-12-24T10:00:00Z", completed_at=f"2026-12-24T10:{int(v):02d}:00Z")
        pasos.append(p)
    out.append({"name": N[cual], "status": est, "conclusion": con or None, "steps": pasos})
print(json.dumps({"jobs": out}))
PY
}
pon() { rm -f "$T"/jobs-*.json "$T/n" "$T/caida"; estado 1 "$@"; }
corre() { : > "$T/out"; PATH="$T/bin:$PATH" GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=1 GITHUB_RUN_ATTEMPT=1 GITHUB_OUTPUT="$T/out" \
  MITAD="${MITAD:-1}" python3 "$S" "$@" > "$T/log" 2>&1; paste -sd ' ' "$T/out"; }

echo "── libre: ¿corro yo esa mitad?"
L="libre --mitad 2"
# shellcheck disable=SC2086
{
pon a:queued:;                        caso "el otro sigue en cola: sí" "$(corre $L)" "correr=si"
pon "a:in_progress::b=m 2=p";         caso "el otro aún compila: sí" "$(corre $L)" "correr=si"
pon "a:in_progress::b=v 2=m";         caso "el otro está en ella: no" "$(corre $L)" "correr=no"
pon "a:completed:success:2=v";        caso "la acabó en verde: no" "$(corre $L)" "correr=no"
pon "a:completed:failure:2=r";        caso "la acabó en rojo: no, el rojo cuenta" "$(corre $L)" "correr=no"
pon "a:completed:success:2=s";        caso "se la saltó: sí" "$(corre $L)" "correr=si"
pon "a:completed:cancelled";          caso "sin máquina: sí" "$(corre $L)" "correr=si"
pon "a:completed:failure:2=m";        caso "murió a medias: sí" "$(corre $L)" "correr=si"
pon "a:in_progress::1=m 2=s";         caso "está en la otra mitad: sí" "$(corre $L)" "correr=si"
pon "o:completed:success";            caso "no hay otro Mac (nocturna, 1.0): sí" "$(corre $L)" "correr=si"
touch "$T/caida";                     caso "la API caída: sí" "$(corre $L)" "correr=si"
}
pon "u:in_progress::1=m";             caso "el ayudante mira a unit" "$(MITAD=2 corre libre --mitad 1)" "correr=no"
pon "a:in_progress::1=s 2=v 1=m";     caso "la primera, corriendo en la segunda vuelta del ayudante: no" "$(corre libre --mitad 1)" "correr=no"
corre libre > /dev/null;              caso "sin --mitad: error, no una respuesta" "$(cat "$T/out")" ""

echo "── sobra: ¿me voy sin compilar?"
export MITAD=2
pon u:queued:;                        caso "el otro no tiene máquina: me quedo" "$(corre sobra)" "sobra=no"
pon "u:in_progress::b=m";             caso "el otro compila: me quedo" "$(corre sobra)" "sobra=no"
pon "u:in_progress::b=3 1=m";         caso "compiló en 3 min: aún llego" "$(corre sobra)" "sobra=no"
pon "u:in_progress::b=25 1=m";        caso "compiló en 25 y ya prueba: no llego" "$(corre sobra)" "sobra=si"
pon "u:in_progress::b=3 1=v 2=m";     caso "el otro ya tiene las dos" "$(corre sobra)" "sobra=si"
pon "u:completed:cancelled";          caso "el otro se quedó sin máquina: me quedo" "$(corre sobra)" "sobra=no"
pon "u:completed:failure:b=25 1=k";   caso "el otro murió a medias: me quedo" "$(corre sobra)" "sobra=no"
touch "$T/caida";                     caso "la API caída: me quedo" "$(corre sobra)" "sobra=no"
unset MITAD

echo "── veredicto"
v() { corre veredicto --cada 0 --tope 2; }
VERDE="build=success pure_1=success pure_2=success contexto=success"
pon "u:completed:success:b=v 1=v c=v 2=s" "a:completed:success:b=v 2=v 1=s c=s";  caso "una mitad cada uno" "$(v)" "$VERDE"
pon "u:completed:success:b=v 1=v c=v 2=v" "a:completed:cancelled";                caso "solo llegó unit" "$(v)" "$VERDE"
pon "u:completed:cancelled" "a:completed:success:b=v 1=s c=s 2=v 1=v c=v";        caso "solo llegó el ayudante" "$(v)" "$VERDE"
pon "u:completed:success:b=v 1=v c=v 2=v";                                        caso "sin ayudante (nocturna)" "$(v)" "$VERDE"
pon "u:completed:cancelled" "a:completed:cancelled";                              caso "ninguno llegó: todo vacío (rojo)" "$(v)" "build= pure_1= pure_2= contexto="
pon "u:completed:success:b=v 1=v c=v 2=s" "a:completed:success:b=v 2=s";          caso "dos jobs verdes y nadie corrió la segunda: vacía (rojo)" "$(v)" "build=success pure_1=success pure_2= contexto=success"
pon "u:completed:success:b=v 1=v c=v 2=s" "a:completed:failure:b=v 2=r";          caso "rojo en el ayudante" "$(v)" "build=success pure_1=success pure_2=failure contexto=success"
pon "u:completed:success:b=v 1=v c=v 2=v" "a:completed:failure:b=v 2=r";          caso "la corrieron los dos y uno en rojo: rojo" "$(v)" "build=success pure_1=success pure_2=failure contexto=success"
pon "u:completed:failure:b=r" "a:completed:success:b=v 2=v 1=v c=v";              caso "unit no compiló y el ayudante lo corrió todo" "$(v)" "$VERDE"
pon "u:completed:success:b=v 1=v c=v 2=s" "a:in_progress::b=v 2=m";               caso "el ayudante no acaba: vacía (rojo) al llegar al tope" "$(v)" "build=success pure_1=success pure_2= contexto=success"
estado 3 "u:completed:success:b=v 1=v c=v 2=s" "a:in_progress::b=v 2=v 1=p"; cp "$T/jobs-1.json" "$T/jobs-2.json"; rm -f "$T/n"
caso "lo espera, y no espera a que cierre el job" "$(v)" "$VERDE"
pon "u:completed:success:b=v 1=v c=v 2=v"; touch "$T/caida";                      caso "la API caída hasta el tope: todo vacío (rojo)" "$(v)" "build= pure_1= pure_2= contexto="

echo "── los nombres son los de qa.yml"
for n in "2:      - name: Unit tests (YalaTests pure-logic, primera mitad)" "1:      - name: Unit tests (YalaTests pure-logic, segunda mitad)" \
         "2:      - name: Unit tests (YalaTests context-based)" "1:    name: Unit tests" "1:    name: Unit tests (ayudante)"; do
  caso "${n#*name: }" "$(grep -cxF -- "${n#*:}" "$W")" "${n%%:*}"
done
caso "Build for testing" "$(sed -n '/^  unit:$/,/^  unit-ayudante:$/p' "$W" | grep -cxF "      - name: Build for testing")" 1
echo
[ "$fallos" = 0 ] && echo "ci-unit-relevo: todo en orden" || { echo "ci-unit-relevo: $fallos caso(s) MAL"; exit 1; }
