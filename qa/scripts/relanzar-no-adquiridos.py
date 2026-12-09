#!/usr/bin/env python3
"""Relanza, una sola vez, los jobs de un run de QA que GitHub no llegó a asignar a ningún runner.

    python3 qa/scripts/relanzar-no-adquiridos.py --repo jur211296/Yala --run <id> [--seco]

Lo llama `.github/workflows/relanzar-no-adquiridos.yml` cuando un run de QA termina en `failure`.
Banco: `qa/scripts/relanzar-no-adquiridos-test.sh` (con un `gh` falso), en el job `coverage-index`.

POR QUÉ (card «CI: relanzar solo los jobs macOS que GitHub no llegó a asignar», 7-dic-2026). Del 19-nov al
2-dic, 11 jobs `xcode-27` murieron sin pasos con la anotación «The job was not acquired by Runner of type
hosted even after multiple attempts». El check `tests` sale rojo, el auto-merge se para y nadie lo relanza.

CÓMO SE VE, MEDIDO en los tres casos del 1 al 3-dic (runs 46667519975, 46699110284 y 47129691738, intento 1):
el job sale `cancelled` (NO `failure`), con 0 pasos, `runner_id` 0 y `runner_name` vacío, y su check run
lleva esa anotación con nivel `failure`. El run sale `failure` porque `tests` lo hereda. Las tres veces se
relanzó a mano con `gh run rerun --failed`, que también relanza los jobs cancelados, y salió verde.

QUÉ RELANZA, Y SOLO ESO:
- solo runs de `pull_request` o `push` (la nocturna y un lanzamiento a mano no: su UI dura horas);
- solo en el primer intento (`run_attempt` 1): si el relanzamiento vuelve a caer, se queda rojo y se ve;
- solo si algún job tiene a la vez 0 pasos, ningún runner y la anotación exacta;
- solo si el run sigue siendo el del commit vigente (la cabeza del PR abierto, o de la rama en un push):
  relanzar un commit viejo de un PR entraría en su grupo de concurrencia y cancelaría el run del nuevo;
- si los demás rojos son solo de jobs que juzgan a otros (VEREDICTOS), relanza los fallidos del run, como
  se hizo a mano. Si hay otro rojo de verdad y un solo job no adquirido, relanza ESE job (GitHub relanza
  con él los que dependen de él) y el rojo de verdad sigue rojo. Con otro rojo de verdad y varios no
  adquiridos no relanza nada: lo dice, y se decide a mano.

Sale 0 tanto si relanza como si no (lo dice en el resumen del job); 1 si la API falla o un dato no cuadra.
"""
import argparse
import json
import os
import subprocess
import sys

ANOTACION = "The job was not acquired by Runner"
EVENTOS = ("pull_request", "push")
# Jobs de `qa.yml` que solo juzgan el resultado de otros (`needs`): su rojo es consecuencia del job no
# adquirido y se relanzan con él. El banco comprueba que estos nombres siguen existiendo en `qa.yml`.
VEREDICTOS = ("tests", "¿Se ha enterado alguien de los rojos de test?")
ROJOS = ("failure", "cancelled", "timed_out")


def gh_api(ruta, metodo="GET"):
    cmd = ["gh", "api", ruta] if metodo == "GET" else ["gh", "api", "-X", metodo, ruta]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"gh api {metodo} {ruta}: {r.stderr.strip() or r.stdout.strip()}")
    return json.loads(r.stdout) if r.stdout.strip() else {}


def no_adquirido(job, anotaciones):
    """Las tres señales juntas: sin pasos, sin runner y la anotación de GitHub."""
    if job.get("conclusion") not in ROJOS or job.get("steps"):
        return False
    if job.get("runner_id") or job.get("runner_name"):
        return False
    return any(ANOTACION in (a.get("message") or "") for a in anotaciones)


def decidir(run, jobs, anotaciones_de, cabeza_vigente):
    """Devuelve (accion, detalle). accion: None, ('run', run_id) o ('job', job_id). Sin efectos."""
    if run.get("conclusion") != "failure":
        return None, f"el run acabó en «{run.get('conclusion')}», no en failure"
    if run.get("event") not in EVENTOS:
        return None, f"evento «{run.get('event')}»: solo se relanzan PR y push"
    if int(run.get("run_attempt") or 1) >= 2:
        return None, f"ya va por el intento {run.get('run_attempt')}: se relanza una sola vez"
    candidatos = [j for j in jobs if j.get("conclusion") in ROJOS and not j.get("steps")]
    sin_runner = [j for j in candidatos if no_adquirido(j, anotaciones_de(j["id"]))]
    if not sin_runner:
        return None, "ningún job no adquirido: el rojo es de otra cosa"
    nombres = ", ".join(j["name"] for j in sin_runner)
    vigente = cabeza_vigente()
    if vigente != run.get("head_sha"):
        return None, f"no adquirido ({nombres}), pero el commit ya no es el vigente: no se relanza"
    reales = [j for j in jobs
              if j.get("conclusion") in ROJOS and j.get("steps") and j.get("name") not in VEREDICTOS]
    if not reales:
        return ("run", run["id"]), f"relanzo los fallidos del run: no adquirido(s) {nombres}"
    otros = ", ".join(j["name"] for j in reales)
    if len(sin_runner) == 1:
        return ("job", sin_runner[0]["id"]), f"relanzo solo {nombres}; el rojo de {otros} es real y se queda"
    return None, f"varios no adquiridos ({nombres}) y un rojo real ({otros}): se decide a mano"


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", required=True)
    ap.add_argument("--run", required=True)
    ap.add_argument("--seco", action="store_true", help="decide y lo dice, sin relanzar")
    a = ap.parse_args(argv)
    R = f"repos/{a.repo}"
    try:
        run = gh_api(f"{R}/actions/runs/{a.run}")
        intento = int(run.get("run_attempt") or 1)
        jobs = gh_api(f"{R}/actions/runs/{a.run}/attempts/{intento}/jobs?per_page=100").get("jobs", [])

        def anotaciones_de(job_id):
            return gh_api(f"{R}/check-runs/{job_id}/annotations")

        def cabeza_vigente():
            if run.get("event") == "pull_request":
                prs = run.get("pull_requests") or []
                if not prs:
                    return None
                pr = gh_api(f"{R}/pulls/{prs[0]['number']}")
                return pr["head"]["sha"] if pr.get("state") == "open" else None
            return gh_api(f"{R}/branches/{run.get('head_branch')}")["commit"]["sha"]

        accion, detalle = decidir(run, jobs, anotaciones_de, cabeza_vigente)
        if accion and not a.seco:
            tipo, ident = accion
            ruta = f"{R}/actions/runs/{ident}/rerun-failed-jobs" if tipo == "run" else f"{R}/actions/jobs/{ident}/rerun"
            gh_api(ruta, metodo="POST")
    except (RuntimeError, KeyError, ValueError, TypeError) as e:
        print(f"❌ relanzar-no-adquiridos: {e}")
        return 1
    linea = f"{'🔁' if accion else '·'} run {a.run}: {detalle}{' (seco)' if accion and a.seco else ''}"
    print(linea)
    resumen = os.environ.get("GITHUB_STEP_SUMMARY")
    if resumen:
        with open(resumen, "a", encoding="utf-8") as fh:
            fh.write(linea + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
