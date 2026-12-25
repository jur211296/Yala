#!/usr/bin/env python3
"""ci-unit-relevo.py — reparte los unit de un PR entre dos Mac, de forma que baste con que llegue uno (YAL-738).

    python3 qa/scripts/ci-unit-relevo.py sobra              # al empezar: ¿me voy sin compilar? → sobra=si|no
    python3 qa/scripts/ci-unit-relevo.py libre --mitad 1|2  # antes de cada mitad: ¿la corro yo? → correr=si|no
    python3 qa/scripts/ci-unit-relevo.py veredicto          # job `tests`: cómo acabó cada pieza, la corriera quien la corriera

POR QUÉ (24-dic-2026). Si un PR necesita dos Mac y GitHub no da uno, espera a que se relance. Si pide uno solo, el día que
sí los da tarda más que antes. Así que pide dos y le vale cualquiera: los dos compilan, `unit` empieza por la primera
mitad y `unit-ayudante` por la segunda; el que acaba la suya coge la otra si nadie la ha empezado.

CÓMO SE SABE. Cada uno mira en la API de GitHub los pasos del otro. Una mitad está cogida si su paso corre o acabó en
verde o en rojo; saltado, cancelado o de un job que murió a medias, no. Si los dos empiezan a la vez, la corren los
dos: sobra una vuelta, no falta ninguna. Si la API no contesta, `libre` dice que sí: se corre de más, nunca de menos.
Context-based va siempre detrás de la primera mitad, en el mismo Mac.

FALLA CERRADO. `veredicto` mira PASOS, no jobs: un job sale verde también cuando se saltó sus pruebas. Una pieza en rojo en
cualquiera de los dos es roja. La que nadie corrió queda vacía y `ci-unit-resultado.sh` la cuenta como rojo.

Entorno: GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_RUN_ATTEMPT, GH_TOKEN, MITAD (1 = `unit`, 2 = `unit-ayudante`) y GITHUB_OUTPUT.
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
MACS = {"1": "Unit tests", "2": "Unit tests (ayudante)"}
COMPILAR = "Build for testing"
PIEZAS = {"pure_1": "Unit tests (YalaTests pure-logic, primera mitad)",
          "pure_2": "Unit tests (YalaTests pure-logic, segunda mitad)",
          "contexto": "Unit tests (YalaTests context-based)"}
# Si el otro compiló en más de esto y ya prueba, este también tardará y llegaría tarde: se va sin compilar.
COMPILA_RAPIDO_MIN = 10
ERRORES = (RuntimeError, OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired)


def jobs():
    ruta = "repos/{GITHUB_REPOSITORY}/actions/runs/{GITHUB_RUN_ID}/attempts/{GITHUB_RUN_ATTEMPT}/jobs?per_page=100"
    r = subprocess.run(["gh", "api", ruta.format(**os.environ)], capture_output=True, text=True, timeout=60)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or "gh api falló")
    return {j["name"]: j for j in json.loads(r.stdout)["jobs"]}


def pasos(job, nombre):
    return [p for p in (job or {}).get("steps") or [] if p["name"] == nombre]


def acabo(job, nombre):
    """`failure`, `success` o vacío. El paso puede estar dos veces en el job, y como mucho corre una."""
    c = {p.get("conclusion") for p in pasos(job, nombre) if p.get("status") == "completed"}
    return "failure" if "failure" in c else "success" if "success" in c else ""


def cogida(job, mitad):
    nombre = PIEZAS[f"pure_{mitad}"]
    corre = any(p.get("status") == "in_progress" for p in pasos(job, nombre)) and job.get("status") != "completed"
    return corre or bool(acabo(job, nombre))


def sobra(otro):
    """No llego a tiempo: el otro ya tiene las dos mitades, o compiló despacio y ya prueba."""
    if not otro:
        return False
    if cogida(otro, "1") and cogida(otro, "2"):
        return True
    if otro.get("status") == "completed" or not (cogida(otro, "1") or cogida(otro, "2")):
        return False
    b = next((p for p in pasos(otro, COMPILAR) if p.get("conclusion") == "success"), None)
    f = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
    return bool(b) and (f(b["completed_at"]) - f(b["started_at"])).total_seconds() > COMPILA_RAPIDO_MIN * 60


def salida(**valores):
    for clave, valor in valores.items():
        print(f"ci-unit-relevo: {clave}={valor}")
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as fh:
                fh.write(f"{clave}={valor}\n")


def veredicto(tope, cada):
    fin, res = time.monotonic() + tope, {}
    while True:
        try:
            t = jobs()
            los = [t.get(n) for n in MACS.values()]
            res = {"build": acabo_alguno(los, COMPILAR), **{k: acabo_alguno(los, n) for k, n in PIEZAS.items()}}
            vivos = [j for j in los if j and j.get("status") != "completed"]
            # Con todo corrido no se espera a nadie; con algo en rojo, tampoco. Un Mac que sigue probando lo que ya está, sobra.
            if all(res[k] for k in PIEZAS) or "failure" in [res[k] for k in PIEZAS] or not vivos:
                break
            print(f"ci-unit-relevo: falta {', '.join(k for k in PIEZAS if not res[k])}; sigue {vivos[0]['name']}", flush=True)
        except ERRORES as e:
            print(f"ci-unit-relevo: la API no contesta, reintento: {e}", flush=True)
        if time.monotonic() >= fin:
            print(f"ci-unit-relevo: tope de {tope} s")
            break
        time.sleep(cada)
    salida(**{k: res.get(k, "") for k in ("build", *PIEZAS)})


def acabo_alguno(los, nombre):
    r = [acabo(j, nombre) for j in los]
    # Que un Mac no compilara no importa si el otro sí; una prueba en rojo, en cambio, es roja la corra quien la corra.
    primero, segundo = ("success", "failure") if nombre == COMPILAR else ("failure", "success")
    return primero if primero in r else segundo if segundo in r else ""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("accion", choices=("sobra", "libre", "veredicto"))
    ap.add_argument("--mitad", choices=("1", "2"))
    ap.add_argument("--tope", type=int, default=5400)
    ap.add_argument("--cada", type=int, default=30)
    a = ap.parse_args()
    if a.accion == "veredicto":
        return veredicto(a.tope, a.cada)
    if a.accion == "libre" and not a.mitad:
        ap.error("libre necesita --mitad")
    otro = MACS["2" if os.environ.get("MITAD") == "1" else "1"]
    try:
        j = jobs().get(otro)
        if a.accion == "sobra":
            return salida(sobra="si" if sobra(j) else "no")
        return salida(correr="no" if cogida(j, a.mitad) else "si")
    except ERRORES as e:
        print(f"ci-unit-relevo: la API no contesta ({e}); ante la duda se corre")
        return salida(**({"sobra": "no"} if a.accion == "sobra" else {"correr": "si"}))


if __name__ == "__main__":
    sys.exit(main())
