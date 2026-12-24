#!/usr/bin/env python3
"""mediana_pr.py — cuánto tarda un PR en verde en el CI, con la cuenta de la auditoría del 23-dic-2026 (YAL-738).

    python3 docs/ci-macos-propuesta/medicion/mediana_pr.py [--corridas 60] [--desde AAAA-MM-DDTHH:MM] [--hasta …]

LA CUENTA: de las últimas 60 corridas de `qa.yml`, las de PR que acabaron en verde, de que nacen a que terminan
(`created_at` → `updated_at`). Incluye la cola y los relanzamientos. Las horas van en UTC.

DOS AVISOS AL COMPARAR.
- Mezcla los PR de solo documentos, que acaban en ~3 min sin pedir ningún Mac: si ese día hay muchos, la mediana
  baja sin que el CI mejore. Por eso saca aparte los PR con código, que son los que dicen algo.
- Una corrida que se relanza días después alarga su propio `updated_at`: la misma ventana medida más tarde da más.
"""
import argparse
import json
import statistics
import subprocess
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

REPO = "jur211296/Yala"


def gh(ruta, jq):
    r = subprocess.run(["gh", "api", ruta, "--jq", jq], capture_output=True, text=True, check=True)
    return [json.loads(x) for x in r.stdout.splitlines()]


def minutos(a, b):
    f = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
    return (f(b) - f(a)).total_seconds() / 60


def fila(nombre, v):
    if not v:
        return f"{nombre}: ninguno"
    v = sorted(v)
    return (f"{nombre}: {len(v)} · mediana {statistics.median(v):.0f} min · p90 {v[int(.9 * (len(v) - 1))]:.0f} · "
            f"máx {v[-1]:.0f} · bajo 60 min: {100 * sum(x < 60 for x in v) / len(v):.0f} %")


ap = argparse.ArgumentParser()
ap.add_argument("--corridas", type=int, default=60)
ap.add_argument("--desde", default="")
ap.add_argument("--hasta", default="9999")
a = ap.parse_args()

runs, pagina = [], 1
while len(runs) < a.corridas and pagina <= 10:
    lote = gh(f"repos/{REPO}/actions/workflows/qa.yml/runs?per_page=100&page={pagina}",
              ".workflow_runs[]|{id,event,conclusion,created_at,updated_at,run_attempt}")
    if not lote:
        break
    runs += [r for r in lote if a.desde <= r["created_at"] <= a.hasta]
    pagina += 1
    if lote[-1]["created_at"] < a.desde:
        break
runs = runs[:a.corridas]
if not runs:
    raise SystemExit("ninguna corrida en esa ventana")
verdes = [r for r in runs if r["event"] == "pull_request" and r["conclusion"] == "success"]
codigo, docs, sin_maquina, pedidas = [], [], 0, 0
with ThreadPoolExecutor(8) as ej:
    todos = list(ej.map(lambda r: gh(f"repos/{REPO}/actions/runs/{r['id']}/jobs?filter=all&per_page=100",
                                     ".jobs[]|{name,labels,runner_name,conclusion,started_at}"), verdes))
for r, jobs in zip(verdes, todos):
    # Un relanzamiento repite en la lista los jobs que ya estaban en verde, con las mismas horas.
    mac = {(j["name"], j["started_at"]): j for j in jobs
           if "xcode-27" in (j["labels"] or []) and j["conclusion"] != "skipped"}.values()
    corrio = any(j["runner_name"] for j in mac)
    (codigo if corrio else docs).append(minutos(r["created_at"], r["updated_at"]))
    pedidas += len(mac)
    sin_maquina += sum(1 for j in mac if not j["runner_name"])
print(f"{len(runs)} corridas, de {runs[-1]['created_at']} a {runs[0]['created_at']} (UTC)")
print(fila("PR en verde (la cuenta de la auditoría)", codigo + docs))
print(fila("  con código", codigo))
print(fila("  solo documentos", docs))
if codigo:
    print(f"  Mac pedidos por los PR con código: {pedidas} ({pedidas / len(codigo):.1f} por PR); "
          f"sin máquina: {sin_maquina} ({100 * sin_maquina / max(1, pedidas):.0f} %)")
