#!/usr/bin/env python3
"""Relanza, hasta 6 veces, los jobs de un run de QA que GitHub no llegó a asignar a ningún runner.

    python3 qa/scripts/relanzar-no-adquiridos.py --repo jur211296/Yala --run <id> [--seco]

Lo llama `.github/workflows/relanzar-no-adquiridos.yml` cuando un run de QA termina en rojo.
Banco: `qa/scripts/relanzar-no-adquiridos-test.sh` (con un `gh` falso), en el job `coverage-index`.

POR QUÉ (card «CI: relanzar solo los jobs macOS que GitHub no llegó a asignar», 7-dic-2026). Del 19-nov al
2-dic, 11 jobs `xcode-27` murieron sin pasos con la anotación «The job was not acquired by Runner of type
hosted even after multiple attempts». El check `tests` sale rojo, el auto-merge se para y nadie lo relanza.

CÓMO SE VE, MEDIDO en los tres casos del 1 al 3-dic (runs 46667519975, 46699110284 y 47129691738, intento 1):
el job sale `cancelled` (NO `failure`), con 0 pasos, `runner_id` 0 y `runner_name` vacío, y su check run
lleva esa anotación con nivel `failure`. El run sale `failure` porque `tests` lo hereda. Las tres veces se
relanzó a mano con `gh run rerun --failed`, que también relanza los jobs cancelados, y salió verde.

QUÉ RELANZA, Y SOLO ESO:
- solo runs de `pull_request` o `push`, y la nocturna (`schedule`, o el `workflow_dispatch` del vigilante
  sobre la rama por defecto). Un lanzamiento a mano sobre otra rama no;
- hasta RELANZAMIENTOS (6) veces por run: del intento 1 al 6. Si el 7.º también cae, se queda rojo y se ve;
- solo si algún job tiene a la vez 0 pasos, ningún runner y la anotación exacta;
- en PR y push, solo si el run sigue siendo el del commit vigente (la cabeza del PR abierto, o de la rama):
  relanzar un commit viejo de un PR entraría en su grupo de concurrencia y cancelaría el run del nuevo;
- si los demás rojos son solo de jobs que juzgan a otros (VEREDICTOS), relanza los fallidos del run, como
  se hizo a mano. Si hay otro rojo de verdad y un solo job no adquirido, relanza ESE job (GitHub relanza
  con él los que dependen de él) y el rojo de verdad sigue rojo. Con otro rojo de verdad y varios no
  adquiridos no relanza nada en un PR o un push: lo dice, y se decide a mano.

LOS DOS MAC DE LOS UNIT VALEN POR UNO (2026-12-24, YAL-738): el que llega corre toda la suite, así que si falta solo uno no
se relanza, y un `tests` en rojo es de verdad. Si faltaron los dos, relanzar los fallidos del run vuelve a pedir ambos.

POR QUÉ 6 (2026-12-23, Jürgen; medición en el PR 1688). El 22 y el 23-dic GitHub no dio máquina al 48 % de los
jobs de PR, y el segundo intento caía igual. Con un relanzamiento pasaba solo ~35 % de los PR; con 6 intentos,
~95 % (estimado). Un job que no arranca no gasta minutos.

LA NOCTURNA, en lo que se aparta:
- no mira el commit vigente: la rama se mueve durante la noche y su run no comparte grupo con nadie;
- vale también si el run acaba `cancelled` (visto en el run 50713746012, sin que nadie lo cancelara), salvo que lo
  haya cancelado una persona;
- con rojos de verdad y varias tandas sin máquina —lo normal: 8 + 5 en el run 51237086403— las relanza DE UNA EN
  UNA, porque GitHub no deja relanzar un job con el run en marcha y relanzar los fallidos repetiría los de verdad;
- solo hasta NOCTURNA_HORAS (12) desde que nació: con la UI en marcha ocupa hasta 4 de los 5 macOS de la cuenta y
  dejaría a los PR sin máquina en plena jornada. Su build compartido, además, caduca al día.

EL AVISO PREGUNTA AQUÍ (2026-12-24, YAL-743). El job `aviso` de `qa.yml` llama con `--desde-aviso` desde dentro del run,
antes de que acabe: contesta `se_relanza=si` en $GITHUB_OUTPUT solo si este mismo criterio va a relanzar TODOS los
fallidos (o sea, sin ningún rojo de verdad), y entonces el aviso calla. Nunca relanza ni sale en rojo: ante la duda, `no`.

Sale 0 tanto si relanza como si no (lo dice en el resumen del job); 1 si la API falla o un dato no cuadra.
"""
import argparse
import datetime
import json
import os
import subprocess
import sys

ANOTACION = "The job was not acquired by Runner"
CANCELADO_A_MANO = "The run was canceled by"
EVENTOS = ("pull_request", "push")
NOCTURNOS = ("schedule", "workflow_dispatch")
RELANZAMIENTOS = 6  # el `if` del workflow lleva el mismo número; el banco comprueba que coinciden
NOCTURNA_HORAS = 12
# Jobs de `qa.yml` que solo juzgan el resultado de otros (`needs`): su rojo es consecuencia del job no
# adquirido y se relanzan con él. El banco comprueba que estos nombres siguen existiendo en `qa.yml`.
AVISO = "¿Se ha enterado alguien de los rojos de test?"
VEREDICTOS = ("tests", AVISO)
# Basta con que uno de los dos llegue a tener máquina. El banco comprueba los nombres en `qa.yml`.
PAREJA = ("Unit tests", "Unit tests (ayudante)")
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


def es_nocturna(run, rama_por_defecto):
    return run.get("event") in NOCTURNOS and run.get("head_branch") == rama_por_defecto()


def horas_desde(fecha, ahora):
    nacio = datetime.datetime.strptime(fecha, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=datetime.timezone.utc)
    return (ahora - nacio).total_seconds() / 3600


def decidir(run, jobs, anotaciones_de, cabeza_vigente, rama_por_defecto, ahora):
    """Devuelve (accion, detalle). accion: None, ('run', run_id) o ('job', job_id). Sin efectos."""
    nocturna = es_nocturna(run, rama_por_defecto)
    if run.get("event") not in EVENTOS and not nocturna:
        return None, f"evento «{run.get('event')}» en {run.get('head_branch')}: solo PR, push y la nocturna"
    if run.get("conclusion") not in (("failure", "cancelled") if nocturna else ("failure",)):
        return None, f"el run acabó en «{run.get('conclusion')}»"
    intento = int(run.get("run_attempt") or 1)
    if intento > RELANZAMIENTOS:
        return None, f"ya va por el intento {intento}: se relanza {RELANZAMIENTOS} veces como mucho"
    rojos = [j for j in jobs if j.get("conclusion") in ROJOS]
    anotaciones = {j["id"]: anotaciones_de(j) for j in rojos if nocturna or not j.get("steps")}
    sin_runner = [j for j in rojos if no_adquirido(j, anotaciones.get(j["id"], []))]
    if not sin_runner:
        return None, "ningún job no adquirido: el rojo es de otra cosa"
    if any(j.get("name") in PAREJA and j.get("steps") for j in jobs):
        falto = [j["name"] for j in sin_runner if j["name"] in PAREJA]
        sin_runner = [j for j in sin_runner if j["name"] not in PAREJA]
        if not sin_runner:
            return None, f"solo faltó {falto[0]}: el otro Mac lo corrió todo y `tests` ya dio el veredicto"
    nombres = ", ".join(j["name"] for j in sin_runner)
    if nocturna:
        if any(CANCELADO_A_MANO in (a.get("message") or "") for lista in anotaciones.values() for a in lista):
            return None, f"no adquirido ({nombres}), pero alguien canceló la nocturna a mano: no se relanza"
        horas = horas_desde(run["created_at"], ahora)
        if horas >= NOCTURNA_HORAS:
            return None, f"no adquirido ({nombres}), pero la nocturna nació hace {horas:.0f} h: no se relanza de día"
    elif cabeza_vigente() != run.get("head_sha"):
        return None, f"no adquirido ({nombres}), pero el commit ya no es el vigente: no se relanza"
    vez = f"relanzamiento {intento} de {RELANZAMIENTOS}"
    reales = [j for j in rojos if j.get("steps") and j.get("name") not in VEREDICTOS]
    if not reales:
        return ("run", run["id"]), f"relanzo los fallidos del run ({vez}): no adquirido(s) {nombres}"
    otros = ", ".join(j["name"] for j in reales)
    if len(sin_runner) == 1 or nocturna:
        quedan = f"; después van {', '.join(j['name'] for j in sin_runner[1:])}" if sin_runner[1:] else ""
        return ("job", sin_runner[0]["id"]), (
            f"relanzo solo {sin_runner[0]['name']} ({vez}){quedan}; el rojo de {otros} es real y se queda")
    return None, f"varios no adquiridos ({nombres}) y un rojo real ({otros}): se decide a mano"


def contesta_al_aviso(si, detalle):
    print(f"{'🔇 calla: ' if si else '📣 avisa: '}{detalle}")
    ruta = os.environ.get("GITHUB_OUTPUT")
    if ruta:
        with open(ruta, "a", encoding="utf-8") as fh:
            fh.write(f"se_relanza={'si' if si else 'no'}\n")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", required=True)
    ap.add_argument("--run", required=True)
    ap.add_argument("--seco", action="store_true", help="decide y lo dice, sin relanzar")
    ap.add_argument("--desde-aviso", action="store_true", help="lo pregunta el job `aviso` con el run en marcha; no relanza")
    a = ap.parse_args(argv)
    R = f"repos/{a.repo}"
    try:
        run = gh_api(f"{R}/actions/runs/{a.run}")
        intento = int(run.get("run_attempt") or 1)

        def jobs_de(n):
            return gh_api(f"{R}/actions/runs/{a.run}/attempts/{n}/jobs?per_page=100").get("jobs", [])

        def anotaciones_de(job):
            """Las del job. Al relanzar UN job, GitHub copia los demás al intento nuevo con otro id y las mismas
            horas: si la copia de un job sin pasos llega sin anotación, vale la del original."""
            propias = gh_api(f"{R}/check-runs/{job['id']}/annotations")
            if propias or job.get("steps"):
                return propias
            huella = [job.get(k) for k in ("name", "started_at", "completed_at")]
            for n in range(intento - 1, 0, -1):
                for previo in jobs_de(n):
                    if [previo.get(k) for k in ("name", "started_at", "completed_at")] == huella:
                        anteriores = gh_api(f"{R}/check-runs/{previo['id']}/annotations")
                        if anteriores:
                            return anteriores
            return propias

        def rama_por_defecto():
            return gh_api(R)["default_branch"]

        def cabeza_vigente():
            if run.get("event") == "pull_request":
                prs = run.get("pull_requests") or []
                if not prs:
                    return None
                pr = gh_api(f"{R}/pulls/{prs[0]['number']}")
                return pr["head"]["sha"] if pr.get("state") == "open" else None
            return gh_api(f"{R}/branches/{run.get('head_branch')}")["commit"]["sha"]

        jobs = jobs_de(intento)
        if a.desde_aviso:
            en_marcha = [j["name"] for j in jobs if j.get("status") != "completed" and j["name"] != AVISO]
            if en_marcha:
                return contesta_al_aviso(False, f"aún corre {', '.join(en_marcha)}: no se sabe cómo acabará el run")
            run["conclusion"] = "failure"  # el run sigue abierto por el propio job `aviso`

        accion, detalle = decidir(run, jobs, anotaciones_de, cabeza_vigente, rama_por_defecto,
                                  datetime.datetime.now(datetime.timezone.utc))
        if a.desde_aviso:
            return contesta_al_aviso(bool(accion) and accion[0] == "run", detalle)
        if accion and not a.seco:
            tipo, ident = accion
            ruta = f"{R}/actions/runs/{ident}/rerun-failed-jobs" if tipo == "run" else f"{R}/actions/jobs/{ident}/rerun"
            gh_api(ruta, metodo="POST")
    except (RuntimeError, KeyError, ValueError, TypeError) as e:
        if a.desde_aviso:
            return contesta_al_aviso(False, f"no pude saber si se relanza ({e})")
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
