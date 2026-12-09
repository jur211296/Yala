#!/usr/bin/env python3
"""Resume una traza de medir.sh por tramos de la ruta.

Uso: analizar.py <traza.trace> <marcas.json> [salida.json]

Por tramo (de una marca a la siguiente; los desplazamientos van de «x» a «x:fin»):
  - congelamientos: hangs potenciales del hilo principal de Yala, uniendo los contiguos (hueco < 5 ms).
    Se cuentan los de más de 100 ms (lo que pide el encargo) y los de más de 50 ms (lo que contó el diagnóstico).
  - peor: el congelamiento más largo del tramo.
  - entrada: en los tramos que empiezan con un toque, desde el toque hasta el final del último congelamiento de más de
    50 ms que empieza
    en los 3 s siguientes y antes de la marca siguiente (0 si no hay ninguno).
  - cps: cuadros mostrados por segundo (pantalla integrada) en los segundos enteros del tramo; mediana y mínimo.
  - cpu: % de CPU de Yala en el tramo (tiempo de usuario + sistema, de Activity Monitor).
  - térmico: estados térmicos vistos en la traza.
"""
import json
import statistics
import subprocess
import sys
import xml.etree.ElementTree as ET
from datetime import datetime

UNIR_NS = 5_000_000


def exportar(trace, xpath):
    out = subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--xpath", xpath],
                         capture_output=True, check=True).stdout
    return ET.fromstring(out)


def tabla(trace, schema):
    try:
        raiz = exportar(trace, f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]')
    except subprocess.CalledProcessError:
        return [], []
    cols = [c.findtext("mnemonic") for c in raiz.iter("col")]
    ids = {}
    filas = []
    for fila in raiz.iter("row"):
        valores = []
        for el in fila:
            for sub in el.iter():
                if "id" in sub.attrib:
                    ids[sub.attrib["id"]] = sub
            real = ids.get(el.attrib["ref"], el) if "ref" in el.attrib else el
            valores.append(real)
        filas.append(valores)
    return cols, filas


def inicio_traza(trace):
    toc = ET.fromstring(subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--toc"],
                                       capture_output=True, check=True).stdout)
    texto = toc.find(".//start-date").text
    return datetime.fromisoformat(texto).timestamp()


def numero(el):
    try:
        return int(el.text)
    except (TypeError, ValueError, AttributeError):
        return None


def main():
    trace, marcas_f = sys.argv[1], sys.argv[2]
    salida = sys.argv[3] if len(sys.argv) > 3 else None
    t0 = inicio_traza(trace)
    marcas = json.load(open(marcas_f))
    rel = [((m["t"] - t0) * 1e9, m["evento"]) for m in marcas]

    # Congelamientos del hilo principal de Yala.
    cols, filas = tabla(trace, "potential-hangs")
    hangs = []
    for f in filas:
        d = dict(zip(cols, f))
        hilo = d["thread"].attrib.get("fmt", "")
        if "Main Thread" in hilo and "(Yala," in hilo:
            hangs.append([numero(d["start"]), numero(d["duration"])])
    hangs.sort()
    unidos = []
    for ini, dur in hangs:
        if unidos and ini - (unidos[-1][0] + unidos[-1][1]) < UNIR_NS:
            unidos[-1][1] = max(unidos[-1][1], ini + dur - unidos[-1][0])
        else:
            unidos.append([ini, dur])

    # Cuadros por segundo.
    cols, filas = tabla(trace, "displayed-surfaces-per-second")
    cps = []
    for f in filas:
        d = dict(zip(cols, f))
        if "Built-In" in (d["display-name"].text or ""):
            cps.append((numero(d["start"]), numero(d["count"])))

    # Estado térmico.
    cols, filas = tabla(trace, "device-thermal-state-intervals")
    termico = []
    for f in filas:
        d = dict(zip(cols, f))
        termico.append((numero(d["start"]), numero(d["duration"]), d["thermal-state"].text))

    # CPU de Yala: tiempo acumulado por muestra.
    cols, filas = tabla(trace, "sysmon-process")
    muestras = {}
    for f in filas:
        d = dict(zip(cols, f))
        p = d["process"].attrib.get("fmt", "")
        if not p.startswith("Yala ("):
            continue
        t = numero(d["time"]) if "time" in d else None
        u, s = numero(d["cpu-total-user"]), numero(d["cpu-total-system"])
        w = numero(d["interrupt-wakeups"]) if "interrupt-wakeups" in d else None
        if t is None or u is None or s is None:
            continue
        muestras.setdefault(p, []).append((t, u + s, w or 0))
    cpu_serie = max(muestras.values(), key=lambda v: max(x[1] for x in v)) if muestras else []
    cpu_serie.sort()

    def despertares_en(a, b):
        dentro = [x for x in cpu_serie if a <= x[0] <= b]
        if len(dentro) < 2:
            return None
        return round((dentro[-1][2] - dentro[0][2]) / ((dentro[-1][0] - dentro[0][0]) / 1e9), 1)

    def cpu_en(a, b):
        dentro = [x for x in cpu_serie if a <= x[0] <= b]
        if len(dentro) < 2:
            return None
        return round(100 * (dentro[-1][1] - dentro[0][1]) / (dentro[-1][0] - dentro[0][0]), 1)

    # Tramos.
    tramos = []
    for i, (ini, ev) in enumerate(rel):
        if ev.startswith("bloque-") or ev.endswith(":fin"):
            continue
        if ev.endswith("-desplazar"):
            fin = next((t for t, e in rel[i + 1:] if e == ev + ":fin"), None)
        else:
            fin = next((t for t, e in rel[i + 1:] if not e.endswith(":fin")), None)
        if fin is None:
            fin = rel[-1][0] + 2e9
        hs = [h for h in unidos if ini <= h[0] < fin]
        entrada = 0
        for h in unidos:
            if h[1] > 50e6 and ini <= h[0] <= min(ini + 3e9, fin):
                entrada = max(entrada, h[0] + h[1] - ini)
        segs = [c for t, c in cps if t >= ini and t + 1e9 <= fin]
        tramos.append({
            "tramo": ev,
            "inicio_s": round(ini / 1e9, 2),
            "duracion_s": round((fin - ini) / 1e9, 1),
            "congelamientos_100": sum(1 for h in hs if h[1] > 100e6),
            "congelamientos_50": sum(1 for h in hs if h[1] > 50e6),
            "peor_ms": round(max((h[1] for h in hs), default=0) / 1e6),
            "entrada_ms": round(entrada / 1e6) if not ev.endswith("-desplazar") else None,
            "cps_mediana": statistics.median(segs) if segs else None,
            "cps_min": min(segs) if segs else None,
            "cpu_yala_pct": cpu_en(ini, fin),
        })

    res = {
        "traza": trace,
        "termico": sorted({t[2] for t in termico}),
        "termico_intervalos": [(round(a / 1e9, 1), round(b / 1e9, 1), c) for a, b, c in termico],
        "congelamientos_total_100": sum(1 for h in unidos if h[1] > 100e6),
        "congelamientos_total_50": sum(1 for h in unidos if h[1] > 50e6),
        "peor_total_ms": round(max((h[1] for h in unidos), default=0) / 1e6),
        "cpu_yala_total_pct": cpu_en(0, 1e15),
        "despertares_yala_s": despertares_en(0, 1e15),
        "tramos": tramos,
    }
    texto = json.dumps(res, ensure_ascii=False, indent=1)
    if salida:
        open(salida, "w").write(texto)
    print(f"térmico: {res['termico']} · congelamientos >100 ms: {res['congelamientos_total_100']} · "
          f">50 ms: {res['congelamientos_total_50']} · peor: {res['peor_total_ms']} ms · CPU Yala: {res['cpu_yala_total_pct']} %")
    print(f"{'tramo':40} {'>100':>5} {'>50':>4} {'peor':>6} {'entrada':>8} {'cps med/min':>12} {'cpu%':>6}")
    for t in tramos:
        c = f"{t['cps_mediana']}/{t['cps_min']}" if t["cps_mediana"] is not None else "-"
        print(f"{t['tramo']:40} {t['congelamientos_100']:>5} {t['congelamientos_50']:>4} {t['peor_ms']:>6} "
              f"{str(t['entrada_ms']) if t['entrada_ms'] is not None else '-':>8} {c:>12} {str(t['cpu_yala_pct']):>6}")


if __name__ == "__main__":
    main()
