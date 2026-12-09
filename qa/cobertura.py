#!/usr/bin/env python3
"""Cargador común del índice de cobertura de QA: un archivo por área en `qa/coverage/`.

POR QUÉ (2026-12-04). `qa/coverage-index.json` era un solo archivo de 1,8 MB que editaban casi todos los
PR: cada merge dejaba a los demás en conflicto, GitHub no corre nuestros merge drivers, y cada empujón de
base reiniciaba un CI de 1 a 2,5 h. Ahora cada área vive en `qa/coverage/<area>.json` y la cabecera chica y
estable en `qa/coverage/_meta.json`. Dos PR que tocan áreas distintas tocan archivos distintos.

Lo que NO se guarda: `_meta.counts`. Se calcula al cargar (antes se guardaba y se desfasó: decía 185 áreas
con 222 en la lista).

La vista fusionada (`cargar`) tiene la forma del archivo viejo — `{"_schema", "_meta", "areas"}` — con las
áreas ordenadas por nombre. Si el árbol no tiene `qa/coverage/_meta.json` (2.4 y 1.0 hasta su próximo merge
de 2.3.1, o un commit viejo), cae a `qa/coverage-index.json` tal cual.

Lo usan `qa/validate-coverage.py`, `qa/qa-sync.py` y `qa/scripts/interfaz-de-lo-tocado.py`.

    python3 qa/cobertura.py vista [--ref R]     # la vista fusionada, en JSON (para quien la quiera en un archivo)
    python3 qa/cobertura.py huella [--ref R]    # sha256 corto de la vista canónica
    python3 qa/cobertura.py partir              # pasa qa/coverage-index.json al formato nuevo (una vez)
    python3 qa/cobertura.py importar SUYO.json --base BASE.json
                                                # un PR viejo que editó el archivo único: aplica a qa/coverage/
                                                # SOLO las áreas (y baselines) que cambió respecto de su base

Un PR abierto antes del 2026-12-04 choca una vez aquí (modify/delete). Para resolverlo, en el merge:

    git show "$(git merge-base HEAD MERGE_HEAD)":qa/coverage-index.json > /tmp/base.json
    git show MERGE_HEAD:qa/coverage-index.json > /tmp/suyo.json
    python3 qa/cobertura.py importar /tmp/suyo.json --base /tmp/base.json && git rm -q qa/coverage-index.json

Banco: bash qa/cobertura-test.sh
"""
import hashlib
import json
import os
import subprocess
import sys

QA_DIR = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(QA_DIR)
CARPETA = "qa/coverage"
META = CARPETA + "/_meta.json"
VIEJO = "qa/coverage-index.json"


class Disco:
    """Lee archivos del árbol de trabajo."""

    def __init__(self, raiz=RAIZ):
        self.raiz = raiz

    def listar(self, top):
        base = os.path.join(self.raiz, top)
        if not os.path.isdir(base):
            return []
        return sorted(os.path.relpath(os.path.join(d, f), self.raiz) for d, _, fs in os.walk(base) for f in fs)

    def leer(self, rel):
        ruta = os.path.join(self.raiz, rel)
        if not os.path.isfile(ruta):
            return None
        with open(ruta, encoding="utf-8") as fh:
            return fh.read()


class DeRef:
    """Lee archivos de un commit sin extraerlo (`git cat-file --batch`, una sola llamada)."""

    def __init__(self, ref, raiz=RAIZ):
        self.raiz, self.ref = raiz, ref
        r = subprocess.run(["git", "-C", raiz, "ls-tree", "-r", "-z", "--name-only", ref, "--", "qa"],
                           capture_output=True, text=True)
        if r.returncode != 0:
            raise SystemExit(f"cobertura: no puedo leer {ref}: {r.stderr.strip()}")
        self.ficheros = [f for f in r.stdout.split("\0") if f]  # -z: nombres no ASCII sin comillas
        self._cache = {}

    def listar(self, top):
        return [f for f in self.ficheros if f.startswith(top + "/")]

    def precargar(self, rels):
        faltan = [r for r in rels if r not in self._cache]
        if not faltan:
            return
        out = subprocess.run(["git", "-C", self.raiz, "cat-file", "--batch"],
                             input="".join(f"{self.ref}:{r}\n" for r in faltan).encode(), capture_output=True).stdout
        i = 0
        for r in faltan:
            fin = out.index(b"\n", i)
            cab = out[i:fin].split()
            if len(cab) < 3 or cab[-1] == b"missing":
                self._cache[r], i = None, fin + 1
                continue
            n = int(cab[2])
            self._cache[r] = out[fin + 1:fin + 1 + n].decode("utf-8")
            i = fin + 1 + n + 1

    def leer(self, rel):
        self.precargar([rel])
        return self._cache[rel]


def contar(areas):
    """Los contadores que antes se guardaban en `_meta.counts`."""
    det = [a for a in areas if a.get("classification") == "deterministic"]
    return {
        "total": len(areas),
        "deterministic": len(det),
        "agentic": sum(1 for a in areas if a.get("classification") == "agentic"),
        "manual": sum(1 for a in areas if a.get("classification") == "manual"),
        "deterministicSinXCUITest": sum(1 for a in det if not str(a.get("coverage", "")).startswith("xcuitest:")),
    }


def formato(lector):
    """'nuevo' si el árbol trae `qa/coverage/_meta.json`, 'viejo' si solo el archivo único, None si nada."""
    if lector.leer(META) is not None:
        return "nuevo"
    if lector.leer(VIEJO) is not None:
        return "viejo"
    return None


def rutas_de_areas(lector):
    return sorted(r for r in lector.listar(CARPETA)
                  if r.endswith(".json") and r != META and "/" not in r[len(CARPETA) + 1:])


def cargar(raiz=None, lector=None):
    """La vista fusionada `{"_schema", "_meta", "areas"}`.

    Lanza FileNotFoundError si no hay índice y ValueError si un archivo no es JSON válido o su `area` no
    coincide con su nombre (así un área copiada a mano con otro nombre no se cuela duplicada).
    """
    lector = lector or Disco(raiz or RAIZ)
    fmt = formato(lector)
    if fmt is None:
        raise FileNotFoundError(f"no hay {META} ni {VIEJO}")
    if fmt == "viejo":
        return _json(lector.leer(VIEJO), VIEJO)
    cab = _json(lector.leer(META), META)
    rels = rutas_de_areas(lector)
    if hasattr(lector, "precargar"):
        lector.precargar(rels)
    areas = []
    for rel in rels:
        area = _json(lector.leer(rel), rel)
        nombre = os.path.basename(rel)[:-5]
        if not isinstance(area, dict) or area.get("area") != nombre:
            got = area.get("area") if isinstance(area, dict) else type(area).__name__
            raise ValueError(f"{rel}: el campo area ({got!r}) no coincide con el nombre del archivo")
        areas.append(area)
    meta = dict(cab.get("_meta", {}))
    meta["counts"] = contar(areas)
    vista = {}
    if "_schema" in cab:
        vista["_schema"] = cab["_schema"]
    vista["_meta"] = meta
    vista["areas"] = areas
    return vista


def _json(texto, rel):
    try:
        return json.loads(texto)
    except ValueError as e:
        raise ValueError(f"JSON inválido en {rel}: {e}") from None


def canonica(vista):
    """Texto canónico de la vista: áreas por nombre, claves ordenadas, counts recalculados."""
    areas = sorted(vista.get("areas", []), key=lambda a: str(a.get("area")))
    meta = dict(vista.get("_meta", {}))
    meta["counts"] = contar(areas)
    v = {"_schema": vista.get("_schema"), "_meta": meta, "areas": areas}
    return json.dumps(v, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def huella(vista):
    return hashlib.sha256(canonica(vista).encode()).hexdigest()[:12]


def volcar(obj):
    return json.dumps(obj, ensure_ascii=False, indent=2) + "\n"


def partir(raiz=RAIZ):
    """Una vez: `qa/coverage-index.json` → `qa/coverage/_meta.json` + un archivo por área."""
    with open(os.path.join(raiz, VIEJO), encoding="utf-8") as fh:
        datos = json.load(fh)
    carpeta = os.path.join(raiz, CARPETA)
    os.makedirs(carpeta, exist_ok=True)
    meta = {k: v for k, v in datos.get("_meta", {}).items() if k != "counts"}
    cab = {"_schema": datos["_schema"], "_meta": meta} if "_schema" in datos else {"_meta": meta}
    with open(os.path.join(raiz, META), "w", encoding="utf-8") as fh:
        fh.write(volcar(cab))
    vistos = set()
    for a in datos.get("areas", []):
        nombre = a.get("area")
        if not nombre or nombre in vistos or "/" in nombre or nombre.startswith("_"):
            raise SystemExit(f"cobertura: área imposible de partir: {nombre!r}")
        vistos.add(nombre)
        with open(os.path.join(carpeta, nombre + ".json"), "w", encoding="utf-8") as fh:
            fh.write(volcar(a))
    return len(vistos)


def importar(suyo, base, raiz=RAIZ):
    """Aplica a `qa/coverage/` lo que una rama del formato viejo cambió respecto de su base. Tres vías por área.

    Un área que la rama no tocó no se escribe (aunque difiera de la carpeta: ese cambio es de otro PR). Un
    área tocada en la rama y también en la carpeta desde la base es un choque: no se pisa, se devuelve.
    """
    with open(suyo, encoding="utf-8") as fh:
        s = json.load(fh)
    with open(base, encoding="utf-8") as fh:
        b = json.load(fh)
    actual = cargar(raiz)
    por = lambda d: {a["area"]: a for a in d.get("areas", [])}
    s_a, b_a, c_a = por(s), por(b), por(actual)
    escritas, choques = [], []
    for nombre in sorted(set(s_a) | set(b_a)):
        mio, antes, ahora = s_a.get(nombre), b_a.get(nombre), c_a.get(nombre)
        if mio == antes:
            continue
        if ahora != antes and ahora != mio:
            choques.append(nombre)
            continue
        ruta = os.path.join(raiz, CARPETA, nombre + ".json")
        if mio is None:
            if os.path.exists(ruta):
                os.remove(ruta)
        else:
            with open(ruta, "w", encoding="utf-8") as fh:
                fh.write(volcar(mio))
        escritas.append(nombre)
    sm = {k: v for k, v in s.get("_meta", {}).items() if k != "counts"}
    bm = {k: v for k, v in b.get("_meta", {}).items() if k != "counts"}
    cab = json.loads(open(os.path.join(raiz, META), encoding="utf-8").read())
    for k in sorted(set(sm) | set(bm)):
        if sm.get(k) != bm.get(k):
            if cab["_meta"].get(k) not in (bm.get(k), sm.get(k)):
                choques.append("_meta." + k)
                continue
            cab["_meta"][k] = sm.get(k)
            escritas.append("_meta." + k)
    with open(os.path.join(raiz, META), "w", encoding="utf-8") as fh:
        fh.write(volcar(cab))
    return escritas, choques


def main(argv):
    if argv and argv[0] == "importar":
        if len(argv) != 4 or argv[2] != "--base":
            print("uso: cobertura.py importar SUYO.json --base BASE.json", file=sys.stderr)
            return 2
        escritas, choques = importar(argv[1], argv[3])
        print(f"cobertura: {len(escritas)} cambio(s) aplicados ({', '.join(escritas) or 'ninguno'})")
        if choques:
            print(f"cobertura: CHOQUE en {', '.join(choques)}: cambió en la rama y en 2.3.1; resuélvelo a mano")
            return 1
        return 0
    if not argv or argv[0] not in ("vista", "huella", "partir"):
        print("uso: cobertura.py vista|huella [--ref R] · cobertura.py partir", file=sys.stderr)
        return 2
    ref = argv[argv.index("--ref") + 1] if "--ref" in argv else None
    if argv[0] == "partir":
        print(f"cobertura: {partir()} áreas en {CARPETA}/")
        return 0
    try:
        vista = cargar(lector=DeRef(ref) if ref else None)
    except (FileNotFoundError, ValueError) as e:
        print(f"cobertura: {e}", file=sys.stderr)
        return 1
    if argv[0] == "vista":
        sys.stdout.write(volcar(vista))
    else:
        print(huella(vista))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
