#!/usr/bin/env bash
# Banco de qa/scripts/relanzar-no-adquiridos.py (2026-12-07). No llama a GitHub: un `gh` falso contesta desde
# un directorio de escenario y apunta cada POST en `post.log`. Corre en el job `coverage-index` y, por eso,
# en el `/gate` (gate-ci-checks.sh lee ese job).
#
# Los datos imitan lo MEDIDO en el run 47129691738 (intento 1, 3-dic): el job no adquirido sale `cancelled`,
# con 0 pasos, `runner_id` 0, `runner_name` vacío y la anotación en su check run; `tests` sale `failure`.
set -uo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../.." && pwd)"
SCRIPT="$AQUI/relanzar-no-adquiridos.py"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fallos=0
caso() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1 — esperaba «$3», salió «$2»"; fallos=$((fallos + 1)); fi; }

mkdir -p "$T/bin"
cat > "$T/bin/gh" <<'FAKE'
#!/usr/bin/env bash
D="$ESCENARIO"
[ "$1" = api ] || { echo "gh falso: $*" >&2; exit 9; }
shift
metodo=GET; [ "${1:-}" = -X ] && { metodo="$2"; shift 2; }
url="$1"
if [ "$metodo" = POST ]; then echo "$url" >> "$D/post.log"; [ -f "$D/post-falla" ] && { echo "HTTP 403" >&2; exit 1; }; exit 0; fi
case "$url" in
  */actions/runs/*/attempts/*/jobs*) f=jobs ;;
  */actions/runs/*)                  f=run ;;
  */check-runs/*/annotations)        id="${url%/annotations}"; f="ann-${id##*/}" ;;
  */pulls/*)                         f=pull ;;
  */branches/*)                      f=branch ;;
  *) echo "gh falso: url desconocida $url" >&2; exit 9 ;;
esac
[ -f "$D/$f.json" ] || { [ "${f%%-*}" = ann ] && { echo '[]'; exit 0; }; echo "gh falso: falta $f.json" >&2; exit 1; }
cat "$D/$f.json"
FAKE
chmod +x "$T/bin/gh"

# escenario NOMBRE EVENTO INTENTO JOBS [--pr-sha S] [--pr-state S] [--rama-sha S]
# JOBS: lista «id:nombre:conclusion:pasos:runner[:anotada]» separada por comas.
escenario() {
  local d="$T/$1"; mkdir -p "$d"
  python3 - "$d" "$@" <<'PY'
import json, sys
d, nombre, evento, intento, jobs = sys.argv[1:6]
opts = dict(zip(sys.argv[6::2], sys.argv[7::2]))
json.dump({"id": 900, "event": evento, "run_attempt": int(intento), "conclusion": opts.get("--conclusion", "failure"),
           "head_sha": "abc", "head_branch": "encargo/x" if evento == "pull_request" else "2.3.1",
           "pull_requests": [] if opts.get("--sin-pr") else [{"number": 7}]}, open(f"{d}/run.json", "w"))
lista = []
for j in jobs.split(","):
    p = j.split(":")
    jid, jn, concl, pasos, runner = p[:5]
    lista.append({"id": int(jid), "name": jn, "conclusion": concl,
                  "steps": [{"name": "x"}] * int(pasos), "runner_id": 0 if runner == "-" else 5,
                  "runner_name": "" if runner == "-" else "GitHub Actions 1"})
    if len(p) > 5:
        msg = p[5] == "a" and "The job was not acquired by Runner of type hosted even after multiple attempts" or "otra cosa"
        json.dump([{"annotation_level": "failure", "message": msg, "path": ".github"}], open(f"{d}/ann-{jid}.json", "w"))
json.dump({"jobs": lista}, open(f"{d}/jobs.json", "w"))
json.dump({"state": opts.get("--pr-state", "open"), "head": {"sha": opts.get("--pr-sha", "abc")}}, open(f"{d}/pull.json", "w"))
json.dump({"commit": {"sha": opts.get("--rama-sha", "abc")}}, open(f"{d}/branch.json", "w"))
PY
}
correr() { ESCENARIO="$T/$1" PATH="$T/bin:$PATH" python3 "$SCRIPT" --repo o/r --run 900 "${@:2}" > "$T/$1/salida" 2>&1; echo $?; }
posts() { cat "$T/$1/post.log" 2>/dev/null | tr '\n' ' ' | sed 's/ $//'; }

echo "── relanzar-no-adquiridos"
NOADQ="11:Unit tests (tanda 1):cancelled:0:-:a"
TESTS="12:tests:failure:6:r"
VERDES="10:Unit tests (build):success:20:r,13:coverage-index:success:36:r"

escenario real pull_request 1 "$VERDES,$NOADQ,$TESTS"
caso "el caso medido sale 0" "$(correr real)" 0
caso "y relanza los fallidos del run, una llamada" "$(posts real)" "repos/o/r/actions/runs/900/rerun-failed-jobs"

escenario intento2 pull_request 2 "$VERDES,$NOADQ,$TESTS"
correr intento2 >/dev/null; caso "intento 2: no relanza (una sola vez)" "$(posts intento2)" ""
caso "y lo dice" "$(grep -c 'una sola vez' "$T/intento2/salida")" 1

escenario sinanot pull_request 1 "$VERDES,11:Unit tests (tanda 1):cancelled:0:-,$TESTS"
correr sinanot >/dev/null; caso "sin anotación (cancelado de verdad): nada" "$(posts sinanot)" ""

escenario otraanot pull_request 1 "$VERDES,11:Unit tests (tanda 1):cancelled:0:-:o,$TESTS"
correr otraanot >/dev/null; caso "con otra anotación: nada" "$(posts otraanot)" ""

escenario conrunner pull_request 1 "$VERDES,11:Unit tests (tanda 1):cancelled:0:r:a,$TESTS"
correr conrunner >/dev/null; caso "con runner asignado: nada" "$(posts conrunner)" ""

escenario conpasos pull_request 1 "$VERDES,11:Unit tests (tanda 1):failure:9:-:a,$TESTS"
correr conpasos >/dev/null; caso "con pasos (rojo de verdad): nada" "$(posts conpasos)" ""

escenario rojoreal pull_request 1 "$VERDES,$NOADQ,14:Unit tests (tanda 2):failure:12:r,$TESTS"
correr rojoreal >/dev/null; caso "otro rojo real + un no adquirido: relanza solo ese job" "$(posts rojoreal)" "repos/o/r/actions/jobs/11/rerun"
caso "y dice que el rojo real se queda" "$(grep -c 'es real y se queda' "$T/rojoreal/salida")" 1

escenario dosyreal pull_request 1 "$VERDES,$NOADQ,15:Unit tests (tanda 3):cancelled:0:-:a,14:Unit tests (tanda 2):failure:12:r,$TESTS"
correr dosyreal >/dev/null; caso "rojo real + dos no adquiridos: nada, a mano" "$(posts dosyreal)" ""
caso "y lo dice" "$(grep -c 'se decide a mano' "$T/dosyreal/salida")" 1

escenario dossolos pull_request 1 "$VERDES,$NOADQ,15:Unit tests (tanda 3):cancelled:0:-:a,$TESTS"
correr dossolos >/dev/null; caso "dos no adquiridos y nada más: relanza los fallidos" "$(posts dossolos)" "repos/o/r/actions/runs/900/rerun-failed-jobs"

escenario build pull_request 1 "10:Unit tests (build):cancelled:0:-:a,13:coverage-index:success:36:r,$TESTS"
correr build >/dev/null; caso "el build no adquirido (tandas saltadas): relanza" "$(posts build)" "repos/o/r/actions/runs/900/rerun-failed-jobs"

escenario viejo pull_request 1 "$VERDES,$NOADQ,$TESTS" --pr-sha def
correr viejo >/dev/null; caso "el PR ya tiene otro commit: nada" "$(posts viejo)" ""

escenario cerrado pull_request 1 "$VERDES,$NOADQ,$TESTS" --pr-state closed
correr cerrado >/dev/null; caso "PR cerrado: nada" "$(posts cerrado)" ""

escenario sinpr pull_request 1 "$VERDES,$NOADQ,$TESTS" --sin-pr 1
correr sinpr >/dev/null; caso "run de PR sin PR asociado: nada" "$(posts sinpr)" ""

escenario push push 1 "$VERDES,$NOADQ,$TESTS"
correr push >/dev/null; caso "push a la rama, commit vigente: relanza" "$(posts push)" "repos/o/r/actions/runs/900/rerun-failed-jobs"

escenario pushviejo push 1 "$VERDES,$NOADQ,$TESTS" --rama-sha def
correr pushviejo >/dev/null; caso "push con la rama ya movida: nada" "$(posts pushviejo)" ""

escenario nocturna schedule 1 "$VERDES,$NOADQ,$TESTS"
correr nocturna >/dev/null; caso "nocturna: nada" "$(posts nocturna)" ""

escenario amano workflow_dispatch 1 "$VERDES,$NOADQ,$TESTS"
correr amano >/dev/null; caso "lanzamiento a mano: nada" "$(posts amano)" ""

escenario verde pull_request 1 "$VERDES,$NOADQ,$TESTS" --conclusion success
correr verde >/dev/null; caso "run en verde: nada" "$(posts verde)" ""

escenario seco pull_request 1 "$VERDES,$NOADQ,$TESTS"
correr seco --seco >/dev/null; caso "--seco decide pero no relanza" "$(posts seco)" ""
caso "y lo dice" "$(grep -c '(seco)' "$T/seco/salida")" 1

escenario falla pull_request 1 "$VERDES,$NOADQ,$TESTS"; touch "$T/falla/post-falla"
caso "si el POST falla, sale 1 (el job se ve rojo)" "$(correr falla)" 1

escenario sinrun pull_request 1 "$VERDES"; rm "$T/sinrun/run.json"
caso "si la API no da el run, sale 1" "$(correr sinrun)" 1

escenario resumen pull_request 1 "$VERDES,$NOADQ,$TESTS"
GITHUB_STEP_SUMMARY="$T/resumen/sum" ESCENARIO="$T/resumen" PATH="$T/bin:$PATH" python3 "$SCRIPT" --repo o/r --run 900 >/dev/null 2>&1
caso "escribe su línea en el resumen del job" "$(grep -c 'run 900' "$T/resumen/sum")" 1

# Los nombres de VEREDICTOS tienen que existir en qa.yml: si uno se renombra, su rojo contaría como «real»
# y el caso medido dejaría de relanzarse en silencio.
for n in $(python3 -c "import importlib.util as u,sys; s=u.spec_from_file_location('r','$SCRIPT'); m=u.module_from_spec(s); s.loader.exec_module(m); print('\n'.join(x.replace(' ','~') for x in m.VEREDICTOS))"); do
  nombre="${n//\~/ }"
  if [ "$nombre" = tests ]; then
    c="$(grep -c '^  tests:$' "$RAIZ/.github/workflows/qa.yml")"
  else
    c="$(grep -cF "name: $nombre" "$RAIZ/.github/workflows/qa.yml")"
  fi
  caso "VEREDICTOS «${nombre}» existe en qa.yml" "$c" 1
done

# El workflow que lo llama: dispara al acabar QA y pide permiso para relanzar.
W="$RAIZ/.github/workflows/relanzar-no-adquiridos.yml"
caso "el workflow escucha a QA" "$(grep -cE "workflows: \[ *'?QA'? *\]" "$W")" 1
caso "con permiso actions: write" "$(grep -c 'actions: write' "$W")" 1
caso "y llama a este script" "$(grep -c 'run: python3 qa/scripts/relanzar-no-adquiridos.py' "$W")" 1
caso "QA se sigue llamando QA" "$(head -1 "$RAIZ/.github/workflows/qa.yml")" "name: QA"

[ "$fallos" = 0 ] && echo "✅ relanzar-no-adquiridos: todo en verde" || echo "❌ relanzar-no-adquiridos: $fallos caso(s) en rojo"
exit $((fallos > 0))
