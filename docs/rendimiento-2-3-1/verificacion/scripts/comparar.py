#!/usr/bin/env python3
"""Tabla antes/después por pantalla a partir de los JSON de analizar.py.

Uso: comparar.py <carpeta-antes> <carpeta-despues|-> > tabla.md
Lee <carpeta>/antes-*.json y <carpeta>/despues-*.json. Sin después («-»), deja la columna vacía.
"""
import glob
import json
import os
import sys

PANTALLAS = [
    ("Panel, desplazar", "panel-desplazar"),
    ("Registros, entrar", "registros-entrar"),
    ("Registros, «Todo el tiempo»", "registros-todo-el-tiempo"),
    ("Registros, «Este mes»", "registros-este-mes"),
    ("Registros, desplazar", "registros-desplazar"),
    ("Estadísticas, Resumen", "estadisticas-resumen"),
    ("Estadísticas, Resumen, desplazar", "estadisticas-resumen-desplazar"),
    ("Estadísticas, Tendencias", "estadisticas-tendencias"),
    ("Estadísticas, Distribución", "estadisticas-distribucion"),
    ("Flujo de caja, entrar", "flujo-de-caja-entrar"),
    ("Flujo de caja, desplazar", "flujo-de-caja-desplazar"),
    ("Comparativa, entrar", "comparativa-entrar"),
    ("Comparativa, desplazar", "comparativa-desplazar"),
    ("Presupuestos, entrar", "presupuestos-entrar"),
    ("Pagos planificados, entrar", "pagos-planificados-entrar"),
    ("Pagos planificados, desplazar", "pagos-planificados-desplazar"),
    ("Compartido, entrar", "compartido-entrar"),
    ("Compartido, desplazar", "compartido-desplazar"),
    ("Bandeja, abrir", "bandeja-abrir"),
    ("Bandeja, desplazar", "bandeja-desplazar"),
    ("Ajustes, abrir", "ajustes-abrir"),
    ("Ajustes, desplazar", "ajustes-desplazar"),
    ("Volver del segundo plano", "volver"),
]


def cargar(carpeta, fase):
    tramos, extra = {}, {}
    if carpeta == "-":
        return tramos, extra
    for f in glob.glob(os.path.join(carpeta, f"{fase}-*.json")):
        if f.endswith(".marcas.json"):
            continue
        d = json.load(open(f))
        nombre = os.path.basename(f)[len(fase) + 1:-5]
        extra[nombre] = d
        for t in d["tramos"]:
            tramos.setdefault(t["tramo"], []).append(t)
    return tramos, extra


def celda(ts):
    if not ts:
        return "—"
    t = ts[0]
    partes = []
    if t.get("entrada_ms") is not None:
        partes.append(f"entra {t['entrada_ms']} ms")
    if t.get("cps_mediana") is not None and t["tramo"].endswith("desplazar"):
        partes.append(f"{t['cps_mediana']:g} cps (mín. {t['cps_min']})")
    partes.append(f"{t['congelamientos_100']} cong. > 100 ms")
    if t["peor_ms"]:
        partes.append(f"peor {t['peor_ms']} ms")
    return " · ".join(partes)


def pestanas(tramos):
    ts = [t for k, v in tramos.items() if k.startswith("pestanas-") for t in v]
    if not ts:
        return "—"
    entradas = [t["entrada_ms"] for t in ts if t.get("entrada_ms") is not None]
    return (f"{len(ts)} cambios · {sum(t['congelamientos_100'] for t in ts)} cong. > 100 ms · "
            f"peor {max((t['peor_ms'] for t in ts), default=0)} ms · entrada máx. {max(entradas, default=0)} ms")


def reposo(extra):
    """El reposo va en trazas de 60 s (reposo-1 … reposo-5): un minuto por trozo, en orden."""
    trozos = sorted((k, v) for k, v in extra.items() if k.startswith("reposo"))
    if not trozos:
        return "—"
    partes = []
    for k, d in trozos:
        partes.append(f"min {k.split('-')[-1]}: CPU {d.get('cpu_yala_total_pct')} %, {'/'.join(d.get('termico', []))}")
    return " · ".join(partes)


def main():
    a_t, a_x = cargar(sys.argv[1], "antes")
    d_t, d_x = cargar(sys.argv[2], "despues")
    print("| Pantalla y gesto | Antes (2.3.1 build 1) | Después (build 2) |")
    print("|---|---|---|")
    for etiqueta, clave in PANTALLAS:
        print(f"| {etiqueta} | {celda(a_t.get(clave))} | {celda(d_t.get(clave))} |")
    print(f"| Cambiar Panel ↔ Registros | {pestanas(a_t)} | {pestanas(d_t)} |")
    print(f"| Reposo 5 min en el Panel | {reposo(a_x)} | {reposo(d_x)} |")


if __name__ == "__main__":
    main()
