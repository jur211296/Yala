#!/usr/bin/env python3
"""Qué código de Yala ocupa el hilo principal durante los congelamientos de un tramo.

Uso: pilas.py <trace> <marcas.json> <evento> <dSYM-DWARF> [top]
"""
import collections
import json
import subprocess
import sys
import xml.etree.ElementTree as ET
from datetime import datetime

trace, marcas_f, evento, dsym = sys.argv[1:5]
top = int(sys.argv[5]) if len(sys.argv) > 5 else 15


def exportar(schema):
    out = subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--xpath",
                          f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'],
                         capture_output=True, check=True).stdout
    return ET.fromstring(out)


toc = ET.fromstring(subprocess.run(["xcrun", "xctrace", "export", "--input", trace, "--toc"],
                                   capture_output=True, check=True).stdout)
t0 = datetime.fromisoformat(toc.find(".//start-date").text).timestamp()
marcas = [((m["t"] - t0) * 1e9, m["evento"]) for m in json.load(open(marcas_f))]
ini = fin = None
for i, (t, e) in enumerate(marcas):
    if e == evento and ini is None:
        ini = t
        fin = marcas[i + 1][0] if i + 1 < len(marcas) else t + 30e9
if ini is None:
    sys.exit(f"sin marca {evento}")

ids = {}


def real(el):
    for sub in el.iter():
        if "id" in sub.attrib:
            ids[sub.attrib["id"]] = sub
    return ids.get(el.attrib["ref"], el) if "ref" in el.attrib else el


# Congelamientos del hilo principal de Yala en la ventana.
raiz = exportar("potential-hangs")
cols = [c.findtext("mnemonic") for c in raiz.iter("col")]
hangs = []
for fila in raiz.iter("row"):
    d = dict(zip(cols, [real(el) for el in fila]))
    if "Main Thread" in d["thread"].attrib.get("fmt", "") and "(Yala," in d["thread"].attrib.get("fmt", ""):
        s, du = int(d["start"].text), int(d["duration"].text)
        if ini <= s < fin + 3e9 and du >= 100e6:
            hangs.append((s, s + du))
print(f"{evento}: {len(hangs)} congelamientos >100 ms, "
      f"{', '.join(str(round((b - a) / 1e6)) + ' ms' for a, b in hangs)}")

ids.clear()
raiz = exportar("time-profile")
yala_bin = set()
load = None
hojas = collections.Counter()
inclusivo = collections.Counter()
total = 0
for fila in raiz.iter("row"):
    els = [real(el) for el in fila]
    t = th = bt = None
    for el in els:
        if el.tag == "sample-time":
            t = int(el.text)
        elif el.tag == "thread":
            th = el.attrib.get("fmt", "")
        elif el.tag in ("backtrace", "tagged-backtrace"):
            bt = el
    if t is None or bt is None or "Main Thread" not in th or "(Yala," not in th:
        continue
    if not any(a <= t <= b for a, b in hangs):
        continue
    total += 1
    propios = []
    for fr in bt.iter("frame"):
        fr = real(fr)
        b = fr.find("binary")
        if b is not None:
            b = real(b)
            if b.attrib.get("name") == "Yala":
                load = b.attrib.get("load-addr")
                propios.append(fr.attrib["addr"])
    if propios:
        hojas[propios[0]] += 1
        for a in set(propios):
            inclusivo[a] += 1

print(f"muestras del hilo principal dentro de los congelamientos: {total}")
addrs = list({a for a, _ in hojas.most_common(top)} | {a for a, _ in inclusivo.most_common(top * 2)})
nombres = {}
if addrs and load:
    out = subprocess.run(["atos", "-o", dsym, "-arch", "arm64", "-l", load, *addrs],
                         capture_output=True, text=True).stdout.splitlines()
    nombres = dict(zip(addrs, out))


def corto(a):
    n = nombres.get(a, a)
    return n if len(n) < 170 else n[:167] + "..."


print("-- marco de Yala más profundo (exclusivo):")
for a, c in hojas.most_common(top):
    print(f"{c:5d} {corto(a)}")
print("-- marcos de Yala en la pila (inclusivo):")
for a, c in inclusivo.most_common(top):
    print(f"{c:5d} {corto(a)}")
