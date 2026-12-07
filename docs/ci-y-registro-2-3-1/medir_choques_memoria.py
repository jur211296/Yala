#!/usr/bin/env python3
"""Mide cuántos pares de PR reales chocarían en el índice de memoria de Frank con el generador de hoy.

Card «Índice de memoria: dos notas nuevas pegadas en el mismo subíndice siguen chocando entre PR» (7-dic-2026).

Qué hace, sin red y sin tocar el repo (trabaja en un clon temporal):
1. Toma los merges de PR en la rama (`--rama`, por defecto origin/2.3.1) de los últimos `--dias` días.
2. De cada PR saca las notas de memoria que AÑADIÓ (ficheros nuevos de `.claude/agent-memory/frank/`, sin
   `MEMORY.md` ni `indice_*.md`) y su ventana de vida: del primer commit propio al merge.
3. Monta una base = la rama de hoy SIN ninguna de esas notas, con el índice regenerado. Para cada PR, una rama
   = base + sus notas + índice regenerado con `scripts/indice_memoria.py --apply`.
4. Para cada par de PR que estuvieron abiertos a la vez, `git merge-tree --write-tree` de sus dos ramas, y
   cuenta si choca en `MEMORY.md` o en un `indice_*.md`.

Así se mide el formato GENERADO de hoy (desde el 4-dic) sobre el tráfico real de notas, también el de los PR
anteriores al 4-dic, que entonces se escribían a mano.

    python3 docs/ci-y-registro-2-3-1/medir_choques_memoria.py [--dias 14] [--rama origin/2.3.1]
"""
import argparse, os, subprocess, sys, tempfile, shutil, itertools, json

MEM = ".claude/agent-memory/frank/"


def git(cwd, *a, check=True, input=None):
    r = subprocess.run(["git", "-C", cwd, *a], capture_output=True, text=True, input=input)
    if check and r.returncode != 0:
        raise SystemExit(f"git {' '.join(a)}: {r.stderr.strip()}")
    return r


def es_nota(ruta):
    nombre = os.path.basename(ruta)
    return ruta.startswith(MEM) and ruta.endswith(".md") and nombre != "MEMORY.md" and not nombre.startswith("indice_")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dias", type=int, default=14)
    ap.add_argument("--rama", default="origin/2.3.1")
    ap.add_argument("--json", help="escribe el detalle aquí")
    a = ap.parse_args()
    repo = git(".", "rev-parse", "--show-toplevel").stdout.strip()

    merges = git(repo, "log", a.rama, "--merges", "--first-parent", f"--since={a.dias} days ago",
                 "--format=%H %ct %s").stdout.splitlines()
    prs = []
    for l in merges:
        sha, ct, asunto = l.split(" ", 2)
        if "Merge pull request #" not in asunto:
            continue
        num = asunto.split("#", 1)[1].split()[0]
        p1, p2 = f"{sha}^1", f"{sha}^2"
        base = git(repo, "merge-base", p1, p2).stdout.strip()
        añadidas = [f for f in git(repo, "diff", "--name-only", "--diff-filter=A", base, p2).stdout.splitlines() if es_nota(f)]
        primero = git(repo, "log", "--format=%ct", f"{base}..{p2}").stdout.split()
        inicio = int(min(primero)) if primero else int(ct)
        prs.append({"pr": num, "abre": inicio, "cierra": int(ct), "notas": añadidas, "head": p2})
    con_notas = [p for p in prs if p["notas"]]

    tmp = tempfile.mkdtemp(prefix="choques-memoria-")
    try:
        clon = os.path.join(tmp, "repo")
        subprocess.run(["git", "clone", "-q", "--shared", "--no-checkout", repo, clon], check=True)
        git(clon, "config", "user.email", "m@m"); git(clon, "config", "user.name", "medida")
        git(clon, "checkout", "-q", "--detach", git(repo, "rev-parse", a.rama).stdout.strip())
        todas = {n for p in con_notas for n in p["notas"]}
        contenido = {}
        for p in con_notas:
            for n in p["notas"]:
                r = git(repo, "show", f"{p['head']}:{n}", check=False)
                contenido[(p["pr"], n)] = r.stdout
        for n in todas:
            ruta = os.path.join(clon, n)
            if os.path.exists(ruta):
                # La versión de hoy (ya absorbida, con metadata.indice) es la que el generador leería.
                contenido.setdefault(("hoy", n), open(ruta, encoding="utf-8").read())
                os.remove(ruta)
        gen = [sys.executable, os.path.join(clon, "scripts/indice_memoria.py"), "--apply", "--repo", clon]
        subprocess.run(gen, capture_output=True, check=True)
        git(clon, "add", "-A"); git(clon, "commit", "-qm", "base sin notas", check=False)
        base = git(clon, "rev-parse", "HEAD").stdout.strip()
        ramas = {}
        for p in con_notas:
            git(clon, "checkout", "-q", "--detach", base)
            for n in p["notas"]:
                texto = contenido.get(("hoy", n)) or contenido[(p["pr"], n)]
                os.makedirs(os.path.dirname(os.path.join(clon, n)), exist_ok=True)
                open(os.path.join(clon, n), "w", encoding="utf-8").write(texto)
            subprocess.run(gen, capture_output=True, check=True)
            git(clon, "add", "-A"); git(clon, "commit", "-qm", f"PR {p['pr']}")
            ramas[p["pr"]] = git(clon, "rev-parse", "HEAD").stdout.strip()
        pares, choques = 0, []
        for x, y in itertools.combinations(con_notas, 2):
            if x["abre"] > y["cierra"] or y["abre"] > x["cierra"]:
                continue  # no estuvieron abiertos a la vez
            pares += 1
            r = git(clon, "merge-tree", "--write-tree", "--name-only", ramas[x["pr"]], ramas[y["pr"]], check=False)
            if r.returncode == 1:
                ficheros = [l for l in r.stdout.splitlines()[1:] if l.startswith(MEM)]
                choques.append({"a": x["pr"], "b": y["pr"], "ficheros": sorted(set(ficheros))})
        res = {"rama": a.rama, "dias": a.dias, "prs": len(prs), "prs_con_notas": len(con_notas),
               "notas": len(todas), "pares_simultaneos": pares, "pares_que_chocan": len(choques), "choques": choques}
        print(json.dumps(res, ensure_ascii=False, indent=1))
        if a.json:
            open(a.json, "w", encoding="utf-8").write(json.dumps(res, ensure_ascii=False, indent=1) + "\n")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
