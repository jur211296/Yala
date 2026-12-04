#!/usr/bin/env python3
"""Cuadra docs/TICKETS.md con el disco: una fila por ticket de tickets/<estado>/, y el conteo de arriba.

Por qué: el índice se mantenía a mano y se desfasó sin avisar (hallazgo h-0a040224d4, 3-dic-2026): 16 tickets
sin fila, 2 filas de tickets que ya no existen y un `|---|---|---|` perdido en mitad de la tabla. Ese separador
partía la tabla en dos: el merge driver de los índices (`indices_merge.py tabla-tickets`) solo contaba las filas
de encima y dejaba el encabezado en «Index (247)» con 1.639 filas. Un índice que no cuadra es peor que no tenerlo,
porque se consulta creyendo que es cierto.

Qué hace, sin tocar nada fuera de la tabla:
- Una fila nueva por ticket del disco sin fila, ARRIBA (el índice pone lo nuevo arriba), en orden de id
  descendente: los ids con fecha quedan del más reciente al más viejo.
- Corrige estado y ruta de las filas cuyo ticket cambió de carpeta.
- Quita las filas de tickets que ya no existen, las repetidas y los separadores `|---|` dentro de la tabla. El
  formato es el que entiende el merge driver: la cabecera `| id | status | path |` y las filas, sin separador.
- Pone en el encabezado `## Index (N)` el número de filas.

Uso:
  python3 scripts/indice_tickets.py            # comprueba; sale 1 y dice qué falla si no cuadra
  python3 scripts/indice_tickets.py --apply    # lo cuadra (idempotente)
  python3 scripts/indice_tickets.py --repo <ruta>
Banco: bash scripts/indice_tickets_test.sh
"""
import argparse
import os
import re
import sys

ESTADOS = ("backlog", "in-progress", "qa", "done", "blocked", "discarded")
RX_CABECERA = re.compile(r"^\|\s*id\s*\|\s*status\s*\|\s*path\s*\|\s*$")
RX_FILA = re.compile(r"^\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|\s*$")
RX_SEPARADOR = re.compile(r"^\|[\s\-:|]+\|\s*$")
RX_CUENTA = re.compile(r"^## Index \((\d+)\)\s*$", re.M)


def tickets_en_disco(repo):
    """{id: (estado, ruta relativa)} de los .md de las seis carpetas de estado."""
    disco = {}
    for estado in ESTADOS:
        carpeta = os.path.join(repo, "tickets", estado)
        if not os.path.isdir(carpeta):
            continue
        for nombre in sorted(os.listdir(carpeta)):
            if nombre.endswith(".md"):
                disco[nombre[:-3]] = (estado, "tickets/%s/%s" % (estado, nombre))
    return disco


def partir(texto):
    """(líneas hasta la cabecera incluida, [(id, estado, ruta)], separadores vistos, líneas de después)."""
    ls = texto.split("\n")
    for i, linea in enumerate(ls):
        if RX_CABECERA.match(linea):
            filas, separadores, j = [], 0, i + 1
            while j < len(ls):
                if RX_SEPARADOR.match(ls[j]):
                    separadores += 1
                else:
                    m = RX_FILA.match(ls[j])
                    if not m:
                        break
                    filas.append((m.group(1), m.group(2), m.group(3)))
                j += 1
            return ls[:i + 1], filas, separadores, ls[j:]
    raise SystemExit("docs/TICKETS.md: no encuentro la cabecera | id | status | path |")


def cuadrar(texto, disco):
    """(texto cuadrado, [problemas encontrados])."""
    antes, filas, separadores, despues = partir(texto)
    problemas = []
    if separadores:
        problemas.append("%d separador(es) |---| dentro de la tabla" % separadores)
    vistos, conservadas = set(), []
    for id_, estado, ruta in filas:
        if id_ in vistos:
            problemas.append("fila repetida: %s" % id_)
            continue
        vistos.add(id_)
        if id_ not in disco:
            problemas.append("fila sin ticket en disco: %s" % id_)
            continue
        if (estado, ruta) != disco[id_]:
            problemas.append("fila con estado o ruta viejos: %s (%s -> %s)" % (id_, ruta, disco[id_][1]))
        conservadas.append(id_)
    nuevos = sorted((k for k in disco if k not in vistos), reverse=True)
    for id_ in nuevos:
        problemas.append("ticket sin fila: %s" % disco[id_][1])
    orden = nuevos + conservadas
    cabeza = "\n".join(antes)
    m = RX_CUENTA.search(cabeza)
    if not m:
        raise SystemExit("docs/TICKETS.md: no encuentro el encabezado ## Index (N)")
    if int(m.group(1)) != len(orden):
        problemas.append("encabezado Index (%s) con %d filas" % (m.group(1), len(orden)))
    cabeza = RX_CUENTA.sub("## Index (%d)" % len(orden), cabeza)
    filas_txt = ["| %s | %s | %s |" % (k, disco[k][0], disco[k][1]) for k in orden]
    return "\n".join([cabeza] + filas_txt + despues), problemas


def main():
    ap = argparse.ArgumentParser(description="Cuadra docs/TICKETS.md con tickets/.")
    ap.add_argument("--repo", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    ap.add_argument("--apply", action="store_true")
    a = ap.parse_args()
    ruta = os.path.join(a.repo, "docs", "TICKETS.md")
    with open(ruta, encoding="utf-8") as f:
        texto = f.read()
    nuevo, problemas = cuadrar(texto, tickets_en_disco(a.repo))
    if a.apply:
        if nuevo != texto:
            with open(ruta, "w", encoding="utf-8") as f:
                f.write(nuevo)
        print("docs/TICKETS.md cuadrado: %d arreglo(s)." % len(problemas))
        return 0
    if problemas:
        print("docs/TICKETS.md no cuadra con tickets/ (%d):" % len(problemas))
        for p in problemas[:40]:
            print("  - " + p)
        if len(problemas) > 40:
            print("  ... y %d más" % (len(problemas) - 40))
        print("Arréglalo con: python3 scripts/indice_tickets.py --apply")
        return 1
    print("docs/TICKETS.md cuadra con tickets/.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
