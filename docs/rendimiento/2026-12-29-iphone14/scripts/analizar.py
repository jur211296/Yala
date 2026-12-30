#!/usr/bin/env python3
"""Resume una traza de Animation Hitches por tramos de la ruta.

Uso: analizar.py <traza.trace> <marcas.json> <salida.json> [--dsym <DWARF>] [--app <nombre del ejecutable>]

Mismas definiciones que docs/rendimiento-2-3-1/verificacion/scripts/analizar.py (5-dic-2026), para poder comparar:
congelamiento = el hilo principal de Yala no atiende (> 50 ms, uniendo los contiguos con hueco < 5 ms); entrada = de
que el toque llega (primer bloqueo del hilo tras la marca) al final del último congelamiento de > 50 ms que empieza en
los 3 s siguientes. No se cuenta desde la marca: por Wi-Fi el toque tarda entre 0,05 y 1,5 s en llegar al teléfono; cps = cuadros mostrados por
segundo en los segundos enteros del tramo (mediana y mínimo).

Añade, por tramo:
  - tirones: filas de la tabla `hitches` de Yala, y ms de tirón por segundo (la medida que usa Apple).
  - pasadas: pasadas fuera de pantalla por fotograma (`hitches-renders`), mediana y máximo, como en noviembre.
  - hilo: % del tramo con el hilo principal de Yala ocupado (muestras de 1 ms del Time Profiler).
  - quien: con --dsym, qué funciones de Yala están en el hilo durante los congelamientos (inclusivo, en muestras).
"""
import argparse, collections, json, os, re, statistics, subprocess, sys, tempfile
import xml.etree.ElementTree as ET
from datetime import datetime

p = argparse.ArgumentParser()
p.add_argument("trace"); p.add_argument("marcas"); p.add_argument("salida")
p.add_argument("--dsym"); p.add_argument("--top", type=int, default=14)
a = p.parse_args()
UNIR = 5_000_000


def toc():
    return ET.fromstring(subprocess.run(["xcrun", "xctrace", "export", "--input", a.trace, "--toc"],
                                        capture_output=True, check=True).stdout)


def tabla(schema):
    """Filas {columna: elemento} con los `ref` resueltos, en streaming."""
    f = tempfile.NamedTemporaryFile(suffix=".xml", delete=False); f.close()
    with open(f.name, "wb") as o:
        subprocess.run(["xcrun", "xctrace", "export", "--input", a.trace, "--xpath",
                        f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'], stdout=o, stderr=subprocess.DEVNULL)
    ids, cols = {}, None
    try:
        for _, el in ET.iterparse(f.name, events=("end",)):
            if el.tag == "schema":
                cols = [c.findtext("mnemonic") for c in el.findall("col")]
            elif el.tag == "row" and cols:
                for s in el.iter():
                    if "id" in s.attrib: ids[s.attrib["id"]] = s
                yield {c: ids.get(v.attrib["ref"], v) if "ref" in v.attrib else v for c, v in zip(cols, list(el))}, ids
    except ET.ParseError:
        return
    finally:
        os.unlink(f.name)


def num(el):
    try: return int(el.text)
    except (TypeError, ValueError, AttributeError): return None


t0 = datetime.fromisoformat(toc().find(".//start-date").text).timestamp()
rel = [((m["t"] - t0) * 1e9, m["evento"]) for m in json.load(open(a.marcas))]
yala = lambda s: re.search(r"\(Yala( Dev)?,", s or "") is not None

hangs = sorted([num(d["start"]), num(d["duration"])] for d, _ in tabla("potential-hangs")
               if "Main Thread" in d["thread"].attrib.get("fmt", "") and yala(d["thread"].attrib.get("fmt")))
unidos = []
for i, d in hangs:
    if unidos and i - sum(unidos[-1]) < UNIR: unidos[-1][1] = max(unidos[-1][1], i + d - unidos[-1][0])
    else: unidos.append([i, d])
cps = [(num(d["start"]), num(d["count"])) for d, _ in tabla("displayed-surfaces-per-second")
       if "Built-In" in (d["display-name"].text or "")]
tir = [(num(d["start"]), num(d["duration"]), (d["narrative-description"].text or "") if "narrative-description" in d else "")
       for d, _ in tabla("hitches") if "Yala" in (d["process"].attrib.get("fmt", "") if "process" in d else "")]
pas = [(num(d["start"]), num(d["offscreen-passes"])) for d, _ in tabla("hitches-renders")
       if "offscreen-passes" in d and num(d["offscreen-passes"]) is not None]
ter = sorted({d["thermal-state"].text for d, _ in tabla("device-thermal-state-intervals") if "thermal-state" in d})

# Hilo principal: (t, [direcciones de Yala, de hoja a raíz])
hilo, load = [], None
for d, ids in tabla("time-profile"):
    th = d.get("thread")
    if th is None or "Main Thread" not in th.attrib.get("fmt", "") or not yala(th.attrib.get("fmt")): continue
    t = num(d.get("time", d.get("sample-time")))
    bt = d.get("stack", d.get("backtrace"))
    propios = []
    if bt is not None:
        for fr in bt.iter("frame"):
            fr = ids.get(fr.attrib["ref"], fr) if "ref" in fr.attrib else fr
            b = fr.find("binary")
            if b is None: continue
            b = ids.get(b.attrib["ref"], b) if "ref" in b.attrib else b
            if b.attrib.get("name") in ("Yala", "Yala Dev"):
                load = b.attrib.get("load-addr"); propios.append(fr.attrib.get("addr"))
    if t is not None: hilo.append((t, propios))

def simbolos(dirs):
    if not (a.dsym and load and dirs): return {}
    dirs = [x for x in dirs if x]
    s = subprocess.run(["atos", "-o", a.dsym, "-arch", "arm64", "-l", load, *dirs], capture_output=True, text=True).stdout.splitlines()
    return dict(zip(dirs, s))

def quien(ventanas):
    inc = collections.Counter(); n = sin = 0
    for t, ps in hilo:
        if any(x <= t <= y for x, y in ventanas):
            n += 1
            if not ps: sin += 1
            for q in set(ps): inc[q] += 1
    nom = simbolos([q for q, _ in inc.most_common(120)])
    por = collections.Counter()
    for q, c in inc.most_common(120):
        s = re.sub(r" \(in Yala[^)]*\)", "", nom.get(q, q)); por[s] = max(por[s], c)
    return {"muestras": n, "sin_codigo_de_yala": sin, "funciones": por.most_common(a.top)}

tramos = []
for i, (ini, ev) in enumerate(rel):
    if ev.startswith("bloque-") or ev.endswith(":fin"): continue
    if ev + ":fin" in [e for _, e in rel[i + 1:]]: fin = next(t for t, e in rel[i + 1:] if e == ev + ":fin")
    else: fin = next((t for t, e in rel[i + 1:] if not e.endswith(":fin")), rel[-1][0] + 2e9)
    dur = (fin - ini) / 1e9
    hs = [h for h in unidos if ini <= h[0] < fin]
    toque = min((h[0] for h in hs), default=ini)
    ent = max([h[0] + h[1] - toque for h in hs if h[1] > 50e6 and h[0] <= toque + 3e9], default=0)
    seg = [c for t, c in cps if t >= ini and t + 1e9 <= fin]
    ts = [x for x in tir if ini <= x[0] < fin]; ps = [q for t, q in pas if ini <= t < fin]
    m = sum(1 for t, _ in hilo if ini <= t < fin)
    # Cuadros por segundo SOLO mientras algo se mueve: huecos de menos de 100 ms entre cuadros de la app. `cps_mediana`
    # cuenta también el rato quieto: Pagos, sin nada que desplazar, daba 28 con 0 tirones (29-dic-2026).
    tt = sorted(t for t, _ in pas if ini <= t < fin); hu = [y - x for x, y in zip(tt, tt[1:]) if y - x < 100e6]
    mov = sum(hu) / 1e9
    tramos.append({
        "tramo": ev, "duracion_s": round(dur, 1), "congelamientos_100": sum(h[1] > 100e6 for h in hs),
        "congelamientos_50": sum(h[1] > 50e6 for h in hs), "peor_ms": round(max((h[1] for h in hs), default=0) / 1e6),
        "congelado_total_ms": round(sum(h[1] for h in hs if h[1] > 50e6) / 1e6), "entrada_ms": round(ent / 1e6),
        "cps_mediana": statistics.median(seg) if seg else None, "cps_min": min(seg) if seg else None,
        "movimiento_s": round(mov, 1), "cps_en_movimiento": round(len(hu) / mov, 1) if mov else None,
        "tiron_ms_s_movimiento": round(sum(x[1] for x in ts) / 1e6 / mov, 1) if mov else None,
        "tirones": len(ts), "tiron_ms_s": round(sum(x[1] for x in ts) / 1e6 / dur, 1) if dur else None,
        "peor_tiron_ms": round(max((x[1] for x in ts), default=0) / 1e6),
        "pasadas_mediana": statistics.median(ps) if ps else None, "pasadas_max": max(ps) if ps else None,
        "fotogramas": len(ps), "hilo_pct": round(m / 10 / dur, 1) if dur else None,
        "quien": quien([(h[0], h[0] + h[1]) for h in hs if h[1] > 80e6]) if a.dsym and any(h[1] > 80e6 for h in hs) else None})
json.dump({"traza": os.path.basename(a.trace), "termico": ter, "tramos": tramos,
           "congelamientos": [[round(i / 1e6), round(d / 1e6)] for i, d in unidos], "marcas_ms": [[round(t / 1e6), e] for t, e in rel]}, open(a.salida, "w"), ensure_ascii=False, indent=1)
print("térmico", ter)
print(f"{'tramo':38}{'>100':>5}{'peor':>6}{'entra':>7}{'cps':>9}{'tir':>4}{'ms/s':>7}{'pasadas':>9}{'hilo%':>7}")
for t in tramos:
    print(f"{t['tramo']:38}{t['congelamientos_100']:>5}{t['peor_ms']:>6}{t['entrada_ms']:>7}"
          f"{str(t['cps_mediana']) + '/' + str(t['cps_min']):>9}{t['tirones']:>4}{str(t['tiron_ms_s']):>7}"
          f"{str(t['pasadas_mediana']) + '/' + str(t['pasadas_max']):>9}{str(t['hilo_pct']):>7}")
