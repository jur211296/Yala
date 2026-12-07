#!/usr/bin/env python3
"""Genera `docs/TICKETS-INDEX.md` desde `tickets/<estado>/<id>.md`. El archivo está ignorado por git.

POR QUÉ (2026-12-04). El índice vivía en `docs/TICKETS.md` y cada PR le añadía su fila arriba y subía el
contador `## Index (N)`: dos PR cualesquiera chocaban en las mismas líneas. GitHub no corre nuestros merge
drivers, así que cada merge dejaba a los demás en conflicto y cada empujón de base reiniciaba un CI de 1 a
2,5 h. Además se desfasaba: el 4-dic decía «Index (257)» con 1.651 filas para 1.666 tickets en disco. La
carpeta ES el estado y el nombre ES el id, así que el índice no aporta nada que no esté en el disco: se
genera, y `docs/TICKETS.md` se queda con las reglas y el esquema.

Determinista: mismo disco, mismo texto, byte a byte (sin fechas de generación). Orden: por estado (los vivos
primero) y, dentro, por id descendente (los ids con fecha quedan del más reciente al más viejo).

    python3 scripts/indice_tickets.py              # verifica: sale 1 si el archivo falta o no cuadra
    python3 scripts/indice_tickets.py --apply      # lo escribe, solo si cambió (idempotente)
    python3 scripts/indice_tickets.py --huella     # sha256 corto del índice que saldría del disco
    python3 scripts/indice_tickets.py --ref R      # con --huella: el índice del árbol del commit R
    python3 scripts/indice_tickets.py --repo <ruta>
    python3 scripts/indice_tickets.py --comprobar  # CI: sale 1 si un mismo id está en dos carpetas de estado

POR QUÉ --comprobar (2026-12-07). En el CI el índice no existe (está ignorado), así que verificarlo no dice
nada. Lo que sí puede salir mal al mover un ticket es copiarlo en vez de moverlo, o que un merge deje el id en
las dos carpetas: el índice saldría con dos filas para un ticket y su estado sería ambiguo. Corre en el job
`coverage-index` (y por eso en el `/gate`).

Banco: bash scripts/indice_tickets_test.sh
"""
import argparse
import hashlib
import os
import subprocess
import sys

ESTADOS = ("in-progress", "qa", "blocked", "backlog", "done", "discarded")
SALIDA = "docs/TICKETS-INDEX.md"


def de_disco(repo):
    """[(estado, id)] de los .md de las seis carpetas de estado (sin subcarpetas)."""
    filas = []
    for estado in ESTADOS:
        carpeta = os.path.join(repo, "tickets", estado)
        if not os.path.isdir(carpeta):
            continue
        for nombre in os.listdir(carpeta):
            if nombre.endswith(".md") and os.path.isfile(os.path.join(carpeta, nombre)):
                filas.append((estado, nombre[:-3]))
    return filas


def de_ref(repo, ref):
    """Lo mismo, leído del árbol de un commit (sin extraerlo)."""
    r = subprocess.run(["git", "-C", repo, "ls-tree", "-r", "-z", "--name-only", ref, "--", "tickets"],
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"indice_tickets: no puedo leer {ref}: {r.stderr.strip()}")
    filas = []
    for ruta in r.stdout.split("\0"):  # -z: nombres no ASCII sin comillas
        partes = ruta.split("/")
        if len(partes) == 3 and partes[1] in ESTADOS and partes[2].endswith(".md"):
            filas.append((partes[1], partes[2][:-3]))
    return filas


def generar(filas):
    por_estado = {e: sorted((i for est, i in filas if est == e), reverse=True) for e in ESTADOS}
    total = sum(len(v) for v in por_estado.values())
    out = [
        "# Índice de tickets (generado)",
        "",
        "<!-- Generado por scripts/indice_tickets.py desde tickets/<estado>/<id>.md. No se edita ni se commitea:",
        "     está en .gitignore y se regenera solo (al abrir sesión, en /gate y tras pull, merge, checkout o rebase).",
        "     Las reglas y el esquema están en docs/TICKETS.md. -->",
        "",
        f"## Index ({total})",
        "",
        " · ".join(f"{e}: {len(por_estado[e])}" for e in ESTADOS),
        "",
        "| id | status | path |",
        "|---|---|---|",
    ]
    for e in ESTADOS:
        for i in por_estado[e]:
            out.append(f"| {i} | {e} | tickets/{e}/{i}.md |")
    return "\n".join(out) + "\n"


def excluir(repo):
    """Pone el índice en `info/exclude` del repo común: así queda ignorado también en las ramas cuyo
    `.gitignore` aún no lo nombra (2.4 y 1.0 hasta su merge de 2.3.1). Sin esto, un worktree creado desde
    2.3.1 y rehecho sobre 2.4 arrastra el archivo generado como «no rastreado» y un `git add -A` lo commitea.
    Vale para todos los worktrees del repo. No falla nunca: si git no responde, no hace nada."""
    r = subprocess.run(["git", "-C", repo, "rev-parse", "--git-common-dir"], capture_output=True, text=True)
    if r.returncode != 0 or not r.stdout.strip():
        return
    comun = r.stdout.strip()
    if not os.path.isabs(comun):
        comun = os.path.join(repo, comun)
    ruta = os.path.join(comun, "info", "exclude")
    patron = "/" + SALIDA
    try:
        actual = open(ruta, encoding="utf-8").read() if os.path.isfile(ruta) else ""
        if patron in actual.split("\n"):
            return
        os.makedirs(os.path.dirname(ruta), exist_ok=True)
        with open(ruta, "a", encoding="utf-8") as fh:
            fh.write(("" if actual.endswith("\n") or not actual else "\n")
                     + "# Índice generado de tickets (scripts/indice_tickets.py)\n" + patron + "\n")
    except OSError:
        return


def duplicados(filas):
    """{id: [estados]} de los ids que están en más de una carpeta de estado."""
    por_id = {}
    for estado, i in filas:
        por_id.setdefault(i, []).append(estado)
    return {i: sorted(e) for i, e in por_id.items() if len(e) > 1}


def huella(texto):
    return hashlib.sha256(texto.encode()).hexdigest()[:12]


def main(argv=None):
    ap = argparse.ArgumentParser(description="Genera docs/TICKETS-INDEX.md desde tickets/.")
    ap.add_argument("--repo", default=None)
    modo = ap.add_mutually_exclusive_group()
    modo.add_argument("--apply", action="store_true", help="escribe el índice si cambió")
    modo.add_argument("--huella", action="store_true", help="imprime la huella del índice que sale del disco")
    modo.add_argument("--comprobar", action="store_true", help="sale 1 si un id está en dos carpetas de estado")
    ap.add_argument("--ref", help="con --huella, lee los tickets de este commit en vez del disco")
    a = ap.parse_args(argv)
    repo = a.repo or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if a.ref and not a.huella:
        ap.error("--ref solo vale con --huella")

    if a.comprobar:
        dobles = duplicados(de_disco(repo))
        for i, estados in sorted(dobles.items()):
            print(f"indice_tickets: «{i}» está en {' y '.join('tickets/' + e for e in estados)}: "
                  "deja solo la carpeta de su estado (mover es mover, no copiar)")
        return 1 if dobles else 0
    texto = generar(de_ref(repo, a.ref) if a.ref else de_disco(repo))
    if a.huella:
        print(huella(texto))
        return 0
    ruta = os.path.join(repo, SALIDA)
    actual = None
    if os.path.isfile(ruta):
        with open(ruta, encoding="utf-8") as fh:
            actual = fh.read()
    if a.apply:
        excluir(repo)
        if actual != texto:
            os.makedirs(os.path.dirname(ruta), exist_ok=True)
            tmp = ruta + ".tmp"
            with open(tmp, "w", encoding="utf-8") as fh:
                fh.write(texto)
            os.replace(tmp, ruta)
            print(f"indice_tickets: {SALIDA} regenerado ({texto.count(chr(10) + '| ') - 1} tickets)")
        return 0
    if actual is None:
        print(f"indice_tickets: falta {SALIDA}. Genéralo con: python3 scripts/indice_tickets.py --apply")
        return 1
    if actual != texto:
        print(f"indice_tickets: {SALIDA} no cuadra con tickets/. Regenera con: python3 scripts/indice_tickets.py --apply")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
