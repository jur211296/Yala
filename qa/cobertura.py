#!/usr/bin/env python3
"""Cargador común del índice de cobertura de QA: un archivo por área en `qa/coverage/`, más sus fragmentos.

CÓMO SE AGREGA COBERTURA (2026-12-16, YAL-523). Un PR no edita `qa/coverage/<area>.json`: agrega un archivo
suyo, `qa/coverage/<area>/<id-del-escenario>.json`:

    {"scenarioIDs": ["2026-12-16-mi-ticket"],            obligatorio, no vacío
     "codeGlobs": ["Yala/App/Logic/Nuevo.swift"],        opcional: se suman a los del área
     "quitaCodeGlobs": ["Yala/App/Viejo.swift"],         opcional: se quitan del área (código movido o borrado)
     "coverage": "unit:YalaTests/… | qué cubre",         obligatorio (puede ir vacío)
     "lastVerified": "2026-12-16"}

Al cargar, el área recibe sus fragmentos en orden de nombre: las listas se unen sin repetidos, los textos de
`coverage` se juntan con « || » y `lastVerified` es la fecha más nueva. Un área sin fragmentos sale igual que
antes. Motivo: el área guarda toda su cobertura en una sola línea, y dos PR de la misma área chocaban siempre
ahí. El 16-dic, cinco de los seis PR en conflicto chocaban solo por eso. `freno()` impide que vuelva. El vigía
de PR escribe este mismo formato cuando saca a un PR de un choque (`~/.claude/scripts/indices_merge.py`).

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

Banco: bash qa/cobertura-test.sh (que corre también qa/cobertura-fragmentos/banco.sh)
"""
import datetime
import hashlib
import json
import os
import re
import subprocess
import sys

QA_DIR = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(QA_DIR)
CARPETA = "qa/coverage"
META = CARPETA + "/_meta.json"
VIEJO = "qa/coverage-index.json"
UNION = " || "
CAMPOS_FRAGMENTO = ("scenarioIDs", "codeGlobs", "quitaCodeGlobs", "coverage", "lastVerified")
# El freno solo para lo escrito desde esta hora (19-dic-2026, 00:00 de Lima); lo anterior sale como aviso.
# El 16-dic había ocho PR abiertos que editaban su área con la instrucción vieja: ponerlos en rojo habría
# trabado justo lo que esto destraba.
FRENO_DESDE = datetime.datetime(2026, 12, 19, 5, tzinfo=datetime.timezone.utc)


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


def rutas_de_fragmentos(lector):
    """Lo que cuelga de una subcarpeta de `qa/coverage/`, sin los archivos ocultos (.DS_Store)."""
    return sorted(r for r in lector.listar(CARPETA)
                  if "/" in r[len(CARPETA) + 1:] and not os.path.basename(r).startswith("."))


def leer_fragmentos(lector, nombres):
    """({área: [(ruta, fragmento)]} en orden de nombre, [errores]). `nombres`: las áreas que existen."""
    rels = rutas_de_fragmentos(lector)
    if hasattr(lector, "precargar"):
        lector.precargar(rels)
    por_area, errores = {}, []
    for rel in rels:
        area, _, resto = rel[len(CARPETA) + 1:].partition("/")
        if "/" in resto or not resto.endswith(".json"):
            errores.append(f"{rel}: un fragmento va en {CARPETA}/<area>/<id-del-escenario>.json")
            continue
        if area not in nombres:
            errores.append(f"{rel}: el área {area!r} no existe (falta {CARPETA}/{area}.json)")
            continue
        try:
            frag = _json(lector.leer(rel), rel)
        except ValueError as e:
            errores.append(str(e))
            continue
        malos = _fallos_del_fragmento(frag)
        if malos:
            errores.append(f"{rel}: " + "; ".join(malos))
        else:
            por_area.setdefault(area, []).append((rel, frag))
    return por_area, errores


def _fallos_del_fragmento(frag):
    if not isinstance(frag, dict):
        return ["no es un objeto JSON"]
    malos = [f"campo desconocido {k!r} (vale: {', '.join(CAMPOS_FRAGMENTO)})" for k in frag if k not in CAMPOS_FRAGMENTO]
    for k in ("scenarioIDs", "codeGlobs", "quitaCodeGlobs"):
        v = frag.get(k, [])
        if not isinstance(v, list) or not all(isinstance(x, str) and x for x in v):
            malos.append(f"{k} tiene que ser una lista de textos")
    if not frag.get("scenarioIDs"):
        malos.append("falta scenarioIDs")
    if not isinstance(frag.get("coverage"), str):
        malos.append("falta coverage (un texto)")
    fecha = frag.get("lastVerified")
    if fecha is not None and not (isinstance(fecha, str) and re.fullmatch(r"\d{4}-\d{2}-\d{2}", fecha)):
        malos.append(f"lastVerified {fecha!r} no es AAAA-MM-DD")
    return malos


def fundir(area, frags):
    """El área con sus fragmentos sumados. Sin fragmentos devuelve el área tal cual."""
    if not frags:
        return area
    res = dict(area)
    quitar = {g for f in frags for g in f.get("quitaCodeGlobs", [])}
    for k in ("scenarioIDs", "codeGlobs"):
        todos = list(area.get(k) or [])
        for f in frags:
            todos += f.get(k, [])
        todos = [x for x in dict.fromkeys(todos) if k != "codeGlobs" or x not in quitar]
        if todos or k in area:
            res[k] = todos
    # «none» es «sin cobertura»: con un fragmento que sí la trae ya no es verdad, y delante taparía su `xcuitest:`.
    textos = [t for t in [area.get("coverage", "")] + [f["coverage"] for f in frags] if t.strip()]
    res["coverage"] = UNION.join([t for t in textos if t.strip() != "none"] or textos[:1])
    fechas = [x for x in [area.get("lastVerified")] + [f.get("lastVerified") for f in frags] if x]
    if fechas:
        res["lastVerified"] = max(fechas)
    return res


def cargar(raiz=None, lector=None, fragmentos=True):
    """La vista fusionada `{"_schema", "_meta", "areas"}`, con los fragmentos sumados a su área.

    Lanza FileNotFoundError si no hay índice y ValueError si un archivo no es JSON válido, si su `area` no
    coincide con su nombre (así un área copiada a mano con otro nombre no se cuela duplicada) o si un
    fragmento está mal. `fragmentos=False`: solo los archivos de área.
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
    if fragmentos:
        por_area, errores = leer_fragmentos(lector, {a["area"] for a in areas})
        if errores:
            raise ValueError("\n      ".join(errores))
        areas = [fundir(a, [f for _, f in por_area.get(a["area"], [])]) for a in areas]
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
    actual = cargar(raiz, fragmentos=False)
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


# ── El freno: un PR no edita la cobertura de un área que ya existe ─────────────────────────────────────────
def areas_editadas(antes, ahora, rels=None):
    """[(ruta, qué cambió)] de las áreas que ya existían y a las que se les cambió la cobertura a mano.

    No cuenta un área nueva, ni un cambio de `classification`: pasar un área a `deterministic` exige que su
    texto EMPIECE por `xcuitest:`, y eso no se puede decir desde un fragmento. `rels`: mirar solo esas rutas.
    """
    viejas = set(rutas_de_areas(antes))
    rels = [r for r in rutas_de_areas(ahora) if r in viejas and (rels is None or r in rels)]
    for lector in (antes, ahora):
        if hasattr(lector, "precargar"):
            lector.precargar(rels)
    res = []
    for rel in rels:
        ta, tb = antes.leer(rel), ahora.leer(rel)
        if ta == tb:
            continue
        if ta is None:  # un clon parcial que no pudo bajar el contenido
            raise ValueError(f"no pude leer {rel} en la rama base")
        a, b = _json(ta, rel), _json(tb, rel)
        if a.get("classification") != b.get("classification"):
            continue
        que = []
        if [x for x in b.get("scenarioIDs") or [] if x not in (a.get("scenarioIDs") or [])]:
            que.append("agrega scenarioIDs")
        if a.get("coverage") != b.get("coverage"):
            que.append("cambia el texto coverage")
        if que:
            res.append((rel, " y ".join(que)))
    return res


def _git(raiz, *args):
    """La salida de git, o None si falla."""
    r = subprocess.run(["git", "-C", raiz, *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def _editadas_desde(raiz, base):
    """`areas_editadas` del árbol de trabajo contra el commit `base`, leyendo solo lo que cambió."""
    rels = _git(raiz, "diff", "--name-only", "--no-renames", base, "--", CARPETA)
    if rels is None:
        raise ValueError(f"no pude comparar con {base[:9]}")
    return areas_editadas(DeRef(base, raiz), Disco(raiz), set(rels.split("\n")))


def _mensaje(rel, que):
    area = os.path.basename(rel)[:-5]
    return (f"FRENO: {rel} {que}. Agrega un fragmento en {CARPETA}/{area}/ en vez de editar {area}.json: "
            f"{CARPETA}/{area}/<id-del-escenario>.json con scenarioIDs, coverage, lastVerified y, si hace falta, "
            f"codeGlobs (o quitaCodeGlobs para un glob que ya no existe). Deja {area}.json como está en la rama "
            f"base. Dos PR que editan la misma área chocan siempre; con fragmentos, nunca.")


def freno(raiz=RAIZ):
    """(errores, avisos). En un PR compara lo que el PR aporta a su rama base; en local, lo que aporta el árbol."""
    evento = os.environ.get("GITHUB_EVENT_NAME")
    if evento == "pull_request":
        return _freno_pr(raiz)
    return ([], []) if evento else _freno_local(raiz)


def _freno_pr(raiz):
    rama, cabeza = os.environ.get("GITHUB_BASE_REF", ""), os.environ.get("GITHUB_HEAD_REF", "")
    # Publicar (2.4 → 1.0) y traer 1.0 de vuelta mueven áreas enteras que ya pasaron por aquí.
    if rama == "1.0" or cabeza.startswith("cierre/") or re.fullmatch(r"\d+(\.\d+)+", cabeza):
        return [], []
    # GitHub prueba el merge del PR con su base: el primer padre es la base. El checkout es superficial, pero el
    # commit dice sus padres igual.
    padres = re.findall(r"^parent (\w+)$", (_git(raiz, "cat-file", "commit", "HEAD") or "").split("\n\n")[0], re.M)
    base = padres[0] if len(padres) == 2 else _git(raiz, "merge-base", f"origin/{rama}", "HEAD")
    if base and _git(raiz, "cat-file", "-e", base + "^{tree}") is None:
        # Sin contenidos (`blob:none`): git baja después solo los de las áreas que cambiaron. Medido el
        # 2026-12-16 con un PR real: 50 s trayendo la base entera.
        poco = ["--depth=1"] if _git(raiz, "rev-parse", "--is-shallow-repository") == "true" else []
        _git(raiz, "fetch", "-q", "--no-tags", "--filter=blob:none", *poco, "origin", base)
    if not base or _git(raiz, "cat-file", "-e", base + "^{tree}") is None:
        return [], ["FRENO sin medir: no pude leer la rama base del PR"]
    creado = _creado_el_pr()
    try:
        msgs = [_mensaje(*x) for x in _editadas_desde(raiz, base)]
    except ValueError as e:
        return [], [f"FRENO sin medir: {e}"]
    if creado and creado < FRENO_DESDE:
        return [], msgs
    return msgs, []


def _creado_el_pr():
    try:
        with open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8") as fh:
            return _fecha(json.load(fh)["pull_request"]["created_at"])
    except (KeyError, OSError, TypeError, ValueError):
        return None


def _fecha(iso):
    return datetime.datetime.fromisoformat(iso.replace("Z", "+00:00"))


def _freno_local(raiz):
    """Lo mismo antes de subir: una sesión cierra sin esperar el CI, así que tiene que enterarse aquí.

    En un worktree (que entrega por PR) es un error; en el árbol principal, que commitea directo, un aviso.
    """
    script = os.path.join(raiz, "qa", "scripts", "base-de-la-rama.sh")
    if not os.path.isfile(script) or _git(raiz, "rev-parse", "HEAD") is None:
        return [], []
    r = subprocess.run(["bash", script], cwd=raiz, capture_output=True, text=True)
    base = _git(raiz, "merge-base", r.stdout.strip(), "HEAD") if r.returncode == 0 else None
    if not base:
        return [], []
    errores, avisos = [], []
    por_pr = _git(raiz, "rev-parse", "--absolute-git-dir") != _git(
        raiz, "rev-parse", "--path-format=absolute", "--git-common-dir")
    for rel, que in _editadas_desde(raiz, base):
        ultimo = _git(raiz, "log", "-1", "--no-merges", "--format=%aI", f"{base}..HEAD", "--", rel)
        sin_commit = _git(raiz, "status", "--porcelain", "--", rel)
        cuando = _ahora() if sin_commit or not ultimo else _fecha(ultimo)
        (errores if por_pr and cuando >= FRENO_DESDE else avisos).append(_mensaje(rel, que))
    return errores, avisos


def _ahora():
    fijo = os.environ.get("COBERTURA_AHORA")  # el banco, que prueba antes y después de FRENO_DESDE
    return _fecha(fijo) if fijo else datetime.datetime.now(datetime.timezone.utc)


def main(argv):
    if argv and argv[0] == "importar":
        if len(argv) != 4 or argv[2] != "--base":
            print("uso: cobertura.py importar SUYO.json --base BASE.json", file=sys.stderr)
            return 2
        escritas, choques = importar(argv[1], argv[3])
        print(f"cobertura: {len(escritas)} cambio(s) aplicados ({', '.join(escritas) or 'ninguno'})")
        if choques:
            print(f"cobertura: CHOQUE en {', '.join(choques)}: cambió en la rama y en la base; resuélvelo a mano")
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
