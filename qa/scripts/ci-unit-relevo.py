#!/usr/bin/env python3
"""ci-unit-relevo.py — quién corre la segunda mitad de los unit: el Mac principal o su ayudante (YAL-738).

    python3 qa/scripts/ci-unit-relevo.py sobra              # ayudante, al empezar: ¿ya no hace falta? → sobra=si|no
    python3 qa/scripts/ci-unit-relevo.py libre              # antes de la segunda mitad: ¿la corro yo? → correr=si|no
    python3 qa/scripts/ci-unit-relevo.py esperar [--tope S] # job `tests`: cómo acabó en el ayudante → resultado=…

POR QUÉ (24-dic-2026). Con dos Mac fijos por PR, si GitHub no da uno, el PR espera a que se relance. Con uno solo, el
día que sí los da el PR tarda más que antes. Así que el segundo es un ayudante: los dos compilan, el principal corre la
primera mitad y la segunda es de quien llegue antes. Sin ayudante, el principal lo corre todo.

CÓMO SE SABE. Cada uno mira en la API de GitHub el paso PASO del otro. Está cogida si ese paso corre o acabó en verde o
en rojo; saltado, cancelado o de un job que murió a medias, no. Si los dos empiezan a la vez, la corren los dos: sobra
una vuelta, no falta ninguna. Si la API no contesta, `libre` dice que sí: se corre de más, nunca de menos.

FALLA CERRADO. `esperar` solo da `success` si el PASO del ayudante acabó en verde: que su JOB salga verde no basta,
porque también sale verde cuando se saltó la mitad. Si se agota el tope o el job acaba sin ese paso, el resultado queda
vacío y `ci-unit-resultado.sh` lo cuenta como rojo.

Entorno: GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_RUN_ATTEMPT, GH_TOKEN, MITAD (1 = principal, 2 = ayudante) y GITHUB_OUTPUT.
Banco: qa/scripts/ci-unit-relevo-test.sh
"""
import argparse
import json
import os
import subprocess
import sys
import time
from datetime import datetime

# Los nombres que llevan en `qa.yml`; el banco comprueba que siguen ahí.
PRINCIPAL = "Unit tests"
AYUDANTE = "Unit tests (ayudante)"
PASO = "Unit tests (YalaTests pure-logic, segunda mitad)"
COMPILAR = "Build for testing"
# Si el principal compiló en más de esto, el ayudante también tardará y llegaría tarde: no se le hace compilar.
COMPILA_RAPIDO_MIN = 10


def jobs():
    ruta = "repos/{GITHUB_REPOSITORY}/actions/runs/{GITHUB_RUN_ID}/attempts/{GITHUB_RUN_ATTEMPT}/jobs?per_page=100"
    r = subprocess.run(["gh", "api", ruta.format(**os.environ)], capture_output=True, text=True, timeout=60)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or "gh api falló")
    return {j["name"]: j for j in json.loads(r.stdout)["jobs"]}


def paso(job, nombre):
    return next((p for p in (job or {}).get("steps") or [] if p["name"] == nombre), {})


def cogida(job):
    p = paso(job, PASO)
    if p.get("status") == "completed":
        return p.get("conclusion") in ("success", "failure")
    return p.get("status") == "in_progress" and job.get("status") != "completed"


def sobra(principal):
    """El ayudante no llega a tiempo: el principal ya está con la segunda mitad, acabó, o compiló despacio y ya acabó."""
    if not principal:
        return False
    if cogida(principal) or (principal.get("status") == "completed" and principal.get("conclusion") == "success"):
        return True
    b = paso(principal, COMPILAR)
    if b.get("conclusion") != "success":
        return False
    f = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
    return (f(b["completed_at"]) - f(b["started_at"])).total_seconds() > COMPILA_RAPIDO_MIN * 60


def salida(clave, valor, porque):
    print(f"ci-unit-relevo: {clave}={valor} — {porque}")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as fh:
            fh.write(f"{clave}={valor}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("accion", choices=("sobra", "libre", "esperar"))
    ap.add_argument("--tope", type=int, default=3600)
    ap.add_argument("--cada", type=int, default=30)
    a = ap.parse_args()
    if a.accion == "esperar":
        fin = time.monotonic() + a.tope
        while True:
            try:
                j = jobs().get(AYUDANTE)
                p = paso(j, PASO)
                if p.get("status") == "completed" and p.get("conclusion") in ("success", "failure"):
                    return salida("resultado", p["conclusion"], f"lo corrió el ayudante: {j.get('html_url', '')}")
                if not j or j.get("status") == "completed":
                    return salida("resultado", "", "el ayudante acabó sin correr la segunda mitad")
            except (RuntimeError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as e:
                print(f"ci-unit-relevo: la API no contesta, reintento: {e}", flush=True)
            if time.monotonic() >= fin:
                return salida("resultado", "", f"el ayudante no acabó en {a.tope} s")
            time.sleep(a.cada)
    otro = AYUDANTE if os.environ.get("MITAD") == "1" else PRINCIPAL
    clave, defecto = ("sobra", "no") if a.accion == "sobra" else ("correr", "si")
    try:
        j = jobs().get(otro)
        if a.accion == "sobra":
            si = sobra(j)
            return salida(clave, "si" if si else "no", f"«{otro}» ya no necesita ayuda" if si else "puede llegar a tiempo")
        ya = cogida(j)
        return salida(clave, "no" if ya else "si", f"la tiene «{otro}»" if ya else f"«{otro}» no la ha empezado")
    except (RuntimeError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as e:
        return salida(clave, defecto, f"la API no contesta ({e}); ante la duda se corre")


if __name__ == "__main__":
    sys.exit(main())
