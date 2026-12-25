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
  */actions/runs/*/attempts/*/jobs*) n="${url#*/attempts/}"; f="jobs-${n%%/*}"; [ -f "$D/$f.json" ] || f=jobs ;;
  */actions/runs/*)                  f=run ;;
  */check-runs/*/annotations)        id="${url%/annotations}"; f="ann-${id##*/}" ;;
  */pulls/*)                         f=pull ;;
  */branches/*)                      f=branch ;;
  repos/o/r)                         echo '{"default_branch": "2.4"}'; exit 0 ;;
  *) echo "gh falso: url desconocida $url" >&2; exit 9 ;;
esac
[ -f "$D/$f.json" ] || { [ "${f%%-*}" = ann ] && { echo '[]'; exit 0; }; echo "gh falso: falta $f.json" >&2; exit 1; }
cat "$D/$f.json"
FAKE
chmod +x "$T/bin/gh"

# escenario NOMBRE EVENTO INTENTO JOBS [--pr-sha S] [--pr-state S] [--rama-sha S] [--rama R] [--horas H]
# JOBS: lista «id:nombre:conclusion:pasos:runner[:anotada]» separada por comas. `anotada`: `a` = no adquirido,
# `m` = cancelado a mano, otra cosa = otro mensaje. `--horas` es hace cuánto nació el run (2 por defecto).
escenario() {
  local d="$T/$1"; mkdir -p "$d"
  python3 - "$d" "$@" <<'PY'
import datetime, json, sys
d, nombre, evento, intento, jobs = sys.argv[1:6]
opts = dict(zip(sys.argv[6::2], sys.argv[7::2]))
json.dump({"id": 900, "event": evento, "run_attempt": int(intento), "conclusion": opts.get("--conclusion", "failure"),
           "head_sha": "abc", "head_branch": opts.get("--rama", "encargo/x" if evento == "pull_request" else "2.4"),
           "created_at": (datetime.datetime.now(datetime.timezone.utc)
                          - datetime.timedelta(hours=float(opts.get("--horas", 2)))).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "pull_requests": [] if opts.get("--sin-pr") else [{"number": 7}]}, open(f"{d}/run.json", "w"))
lista = []
for j in jobs.split(","):
    p = j.split(":")
    jid, jn, concl, pasos, runner = p[:5]
    lista.append({"id": int(jid), "name": jn, "started_at": f"t-{jn}",
                  "status": "in_progress" if concl == "-" else "completed", "completed_at": f"t-{jn}", "conclusion": None if concl == "-" else concl,
                  "steps": [{"name": "x"}] * int(pasos), "runner_id": 0 if runner == "-" else 5,
                  "runner_name": "" if runner == "-" else "GitHub Actions 1"})
    if len(p) > 5:
        msg = {"a": "The job was not acquired by Runner of type hosted even after multiple attempts",
               "m": "The run was canceled by @alguien."}.get(p[5], "otra cosa")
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

for n in 2 3 4 5 6; do
  escenario "intento$n" pull_request "$n" "$VERDES,$NOADQ,$TESTS"
  correr "intento$n" >/dev/null; caso "intento $n sin máquina: relanza" "$(posts "intento$n")" "repos/o/r/actions/runs/900/rerun-failed-jobs"
done
caso "y dice cuántos lleva" "$(grep -c 'relanzamiento 6 de 6' "$T/intento6/salida")" 1
escenario intento7 pull_request 7 "$VERDES,$NOADQ,$TESTS"
caso "intento 7: ya no relanza, sale 0" "$(correr intento7)" 0
caso "y no llama a GitHub" "$(posts intento7)" ""
caso "y lo dice" "$(grep -c '6 veces como mucho' "$T/intento7/salida")" 1

# Un rojo de verdad no se relanza en ningún intento, tampoco cuando el anterior cayó por falta de máquina.
for n in 1 2 6; do
  escenario "soloreal$n" pull_request "$n" "$VERDES,11:Unit tests (tanda 1):failure:17:r:o,$TESTS"
  correr "soloreal$n" >/dev/null; caso "fallo real en el intento $n: nada" "$(posts "soloreal$n")" ""
done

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

# La nocturna. La lanza el vigilante con `workflow_dispatch` sobre la rama por defecto; `schedule` es el respaldo.
UI6="21:UI tests (tanda 6):cancelled:0:-:a"
UI9="22:UI tests (tanda 9):cancelled:0:-:a"
UIREAL="23:UI tests (tanda 5):failure:14:r:o"
TODOS="repos/o/r/actions/runs/900/rerun-failed-jobs"
for ev in schedule workflow_dispatch; do
  escenario "noct-$ev" "$ev" 1 "$VERDES,$UI6,$UI9" --rama-sha def
  correr "noct-$ev" >/dev/null; caso "nocturna ($ev) sin máquina, con la rama ya movida: relanza" "$(posts "noct-$ev")" "$TODOS"
done
escenario noctunit workflow_dispatch 1 "$VERDES,$NOADQ,$TESTS"
correr noctunit >/dev/null; caso "nocturna, unit sin máquina: relanza" "$(posts noctunit)" "$TODOS"
escenario noct6 workflow_dispatch 6 "$VERDES,$UI6"
correr noct6 >/dev/null; caso "nocturna, intento 6: relanza" "$(posts noct6)" "$TODOS"
escenario noct7 workflow_dispatch 7 "$VERDES,$UI6"
correr noct7 >/dev/null; caso "nocturna, intento 7: nada" "$(posts noct7)" ""
escenario noctcanc workflow_dispatch 1 "$VERDES,$UI6" --conclusion cancelled
correr noctcanc >/dev/null; caso "nocturna que acaba «cancelled» sola: relanza" "$(posts noctcanc)" "$TODOS"
escenario noctmano workflow_dispatch 1 "$VERDES,$UI6,24:UI tests (tanda 1):cancelled:9:r:m" --conclusion cancelled
correr noctmano >/dev/null; caso "nocturna cancelada por una persona: nada" "$(posts noctmano)" ""
escenario noctreal workflow_dispatch 1 "$VERDES,$UIREAL"
correr noctreal >/dev/null; caso "nocturna con un fallo real y nada más: nada" "$(posts noctreal)" ""
escenario noctmixta workflow_dispatch 1 "$VERDES,$UIREAL,$UI6,$UI9"
correr noctmixta >/dev/null; caso "nocturna, fallo real + dos sin máquina: solo la primera sin máquina" "$(posts noctmixta)" "repos/o/r/actions/jobs/21/rerun"
caso "y dice cuál va después" "$(grep -c 'después van UI tests (tanda 9)' "$T/noctmixta/salida")" 1
# Al relanzar la 6, GitHub copia la 9 al intento 2 con otro id; si llega sin anotación, vale la del original.
escenario noctcopia workflow_dispatch 1 "$VERDES,$UIREAL,$UI6,$UI9"; mv "$T/noctcopia/jobs.json" "$T/noctcopia/jobs-1.json"
escenario noctcopia workflow_dispatch 2 "$VERDES,33:UI tests (tanda 5):failure:14:r,31:UI tests (tanda 6):success:15:r,32:UI tests (tanda 9):cancelled:0:-"
correr noctcopia >/dev/null; caso "nocturna, intento 2: sigue con la copia sin anotación" "$(posts noctcopia)" "repos/o/r/actions/jobs/32/rerun"
escenario noctjoven workflow_dispatch 2 "$VERDES,$UI6" --horas 11.9
correr noctjoven >/dev/null; caso "nocturna de hace 11,9 h: relanza" "$(posts noctjoven)" "$TODOS"
escenario noctvieja workflow_dispatch 2 "$VERDES,$UI6" --horas 12.1
correr noctvieja >/dev/null; caso "nocturna de hace 12,1 h: nada, ya es de día" "$(posts noctvieja)" ""

escenario amano workflow_dispatch 1 "$VERDES,$NOADQ,$TESTS" --rama prueba/x
correr amano >/dev/null; caso "lanzamiento a mano en otra rama: nada" "$(posts amano)" ""

escenario prcanc pull_request 1 "$VERDES,$NOADQ" --conclusion cancelled
correr prcanc >/dev/null; caso "PR cancelado (push nuevo): nada" "$(posts prcanc)" ""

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

# Los dos Mac de los unit (2026-12-24): si llegó uno, no se relanza; si faltan los dos, se piden los dos.
SINU="11:Unit tests:cancelled:0:-:a"; SINA="16:Unit tests (ayudante):cancelled:0:-:a"
escenario soloayuda pull_request 1 "11:Unit tests:success:20:r,12:tests:success:6:r,$SINA"
correr soloayuda >/dev/null; caso "faltó el ayudante: nada" "$(posts soloayuda)" ""
escenario solounit pull_request 1 "$SINU,16:Unit tests (ayudante):success:20:r,12:tests:success:6:r"
correr solounit >/dev/null; caso "faltó unit y el ayudante lo corrió: nada" "$(posts solounit)" ""
escenario unityrojo pull_request 1 "$SINU,16:Unit tests (ayudante):failure:20:r,$TESTS"
correr unityrojo >/dev/null; caso "faltó unit y el ayudante dio rojo: nada, es de verdad" "$(posts unityrojo)" ""
escenario faltanambos pull_request 1 "$SINU,$SINA,$TESTS"
correr faltanambos >/dev/null; caso "faltan los dos: relanza los fallidos" "$(posts faltanambos)" "repos/o/r/actions/runs/900/rerun-failed-jobs"
escenario empuja push 1 "$SINU,16:Unit tests (ayudante):skipped:0:-,$TESTS"
correr empuja >/dev/null; caso "un push, sin ayudante: relanza unit" "$(posts empuja)" "repos/o/r/actions/runs/900/rerun-failed-jobs"
for n in "Unit tests" "Unit tests (ayudante)"; do
  caso "PAREJA «${n}» existe en qa.yml" "$(grep -cxF "    name: $n" "$RAIZ/.github/workflows/qa.yml")" 1
done

# El job `aviso` pregunta desde dentro del run si se va a relanzar solo (2026-12-24, YAL-743). Calla solo si se
# relanzan todos los fallidos; con un rojo de verdad, sin intentos o ante cualquier duda, avisa.
AVISO="90:¿Se ha enterado alguien de los rojos de test?:-:3:r"
aviso() { # aviso DESCRIPCIÓN ESCENARIO ESPERADO
  : > "$T/$2/out"
  GITHUB_OUTPUT="$T/$2/out" ESCENARIO="$T/$2" PATH="$T/bin:$PATH" python3 "$SCRIPT" --repo o/r --run 900 --desde-aviso > "$T/$2/salida" 2>&1
  caso "aviso, $1 → $3" "$? $(sed -n 's/^se_relanza=//p' "$T/$2/out")" "0 $3"
  caso "  y nunca relanza él" "$(posts "$2")" ""
}
for n in 1 3 6; do
  escenario "av$n" pull_request "$n" "$SINU,$SINA,$TESTS,$AVISO"; aviso "sin máquina, intento $n" "av$n" si
done
escenario av7 pull_request 7 "$SINU,$SINA,$TESTS,$AVISO"; aviso "sin máquina, intentos agotados" av7 no
escenario avreal pull_request 1 "11:Unit tests:failure:20:r,16:Unit tests (ayudante):success:20:r,$TESTS,$AVISO"; aviso "fallo de verdad" avreal no
escenario avmixto pull_request 1 "$SINU,$SINA,14:coverage-index:failure:9:r,$TESTS,$AVISO"; aviso "sin máquina y otro check en rojo" avmixto no
escenario avpend pull_request 1 "$SINU,16:Unit tests (ayudante):-:0:-,$TESTS,$AVISO"; aviso "un Mac aún en cola" avpend no
escenario avviejo pull_request 1 "$SINU,$SINA,$TESTS,$AVISO" --pr-sha def; aviso "commit que ya no es el vigente" avviejo no
escenario avnoct workflow_dispatch 1 "$VERDES,$UI6,$UI9,$AVISO"; aviso "nocturna, solo tandas sin máquina" avnoct si
escenario avnoctm workflow_dispatch 1 "$VERDES,$UIREAL,$UI6,$AVISO"; aviso "nocturna con una tanda en rojo" avnoctm no
escenario avsinapi pull_request 1 "$SINU,$SINA,$TESTS,$AVISO"; rm "$T/avsinapi/run.json"; aviso "la API no contesta" avsinapi no

# El workflow que lo llama: dispara al acabar QA y pide permiso para relanzar.
W="$RAIZ/.github/workflows/relanzar-no-adquiridos.yml"
caso "el workflow escucha a QA" "$(grep -cE "workflows: \[ *'?QA'? *\]" "$W")" 1
caso "con permiso actions: write" "$(grep -c 'actions: write' "$W")" 1
caso "con el mismo tope que el script" "$(grep -oE 'workflow_run.run_attempt <= [0-9]+' "$W")" "workflow_run.run_attempt <= $(sed -nE 's/^RELANZAMIENTOS = ([0-9]+).*/\1/p' "$SCRIPT")"
caso "deja pasar a la nocturna cancelada" "$(grep -c '\["schedule", "workflow_dispatch"\]' "$W")" 1
caso "y llama a este script" "$(grep -c 'run: python3 qa/scripts/relanzar-no-adquiridos.py' "$W")" 1
caso "QA se sigue llamando QA" "$(head -1 "$RAIZ/.github/workflows/qa.yml")" "name: QA"

[ "$fallos" = 0 ] && echo "✅ relanzar-no-adquiridos: todo en verde" || echo "❌ relanzar-no-adquiridos: $fallos caso(s) en rojo"
exit $((fallos > 0))
