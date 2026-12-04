#!/usr/bin/env python3
"""Genera el índice de la memoria de un agente (`MEMORY.md` + `indice_*.md`) desde sus notas.

POR QUÉ (2026-12-04). Cada PR añadía a mano su línea a `MEMORY.md` o a un subíndice, en el mismo sitio que
los demás PR, y sin merge driver: choques en GitHub en casi todos los merges. Además el índice se había
desbordado (438 líneas, 61,7 KB, con Claude Code cargando solo 25 KB) y 301 notas aparecían dos veces.

POR QUÉ SIGUE COMMITEADO. Claude Code mete `MEMORY.md` en el prompt del agente «al arrancar la sesión», y su
documentación no dice si eso pasa antes o después de los hooks de SessionStart; en un clon sin nuestros
hooks (una sesión en la nube) nada lo regeneraría. Así que no se ignora: se commitea, pero solo lo escribe
este generador, con una nota por línea y ordenado por nombre de archivo dentro de cada sección. Dos PR con
notas nuevas tocan líneas distintas y git los fusiona sin driver salvo que caigan pegadas.

DE DÓNDE SALE CADA LÍNEA. De la nota: `metadata.indice` dice su sección, `metadata.titulo` (si lo hay) el
texto del enlace —si no, el `name`— y `description`, recortada, el resto. Las secciones están en SECCIONES.

LAS LÍNEAS A MANO NO SE PIERDEN. Claude Code pide a cada agente añadir su línea al índice. Al escribir,
el generador «absorbe» esas líneas: si una nota todavía no tiene `metadata.indice`, toma la sección donde
está su línea (y su texto como `titulo`) y lo guarda en la nota. Una nota que no aparece en ningún índice y
no trae sección va a `indice_sin_clasificar.md`.

    python3 scripts/indice_memoria.py                    # verifica: 1 si el índice no es el que sale de las notas
    python3 scripts/indice_memoria.py --apply            # absorbe lo puesto a mano y escribe (solo si cambió)
    python3 scripts/indice_memoria.py --huella [--ref R] # sha256 corto del índice generado (de un commit: --ref)
    python3 scripts/indice_memoria.py --agente frank --repo <ruta>

Un PR abierto antes del 2026-12-04 que añadió su línea a mano choca una vez en estos archivos. En el merge,
quédate con la versión de la rama del PR (la que tiene su línea) y regenera: la línea pasa a su nota.

    cd .claude/agent-memory/frank && git checkout --ours -- MEMORY.md indice_*.md && cd -   # «ours» = el PR
    python3 scripts/indice_memoria.py --apply && git add .claude/agent-memory/frank/

Banco: bash scripts/indices/indices_test.sh
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

INDICE = "MEMORY.md"
MAX_DESC = 120
TOPE_RAIZ = 24 * 1024

# slug -> (archivo, título del enlace en MEMORY.md, gancho del enlace). `raiz` va dentro de MEMORY.md.
SECCIONES = {
    "raiz": (INDICE, "Cómo trabaja Jürgen", ""),
    "medir-y-entregar": ("indice_medir_y_entregar.md", "Cómo mido y cómo entrego",
                         "tests, gate, CI, QA, telemetría, mutantes. Antes de medir o preparar QA."),
    "simulador-y-capturas": ("indice_simulador_y_capturas.md", "Simulador y capturas",
                             "axe, XCUITest conductor, iPad y Duo, capturas, vídeo, antes/después."),
    "lecciones-de-codigo": ("indice_lecciones_de_codigo.md", "Lecciones de código y de copy",
                            "gates que fallan abiertos, techos, reintentos, herencias de moldes y de copy. "
                            "Antes de diseñar un arreglo y en la review."),
    "estado-del-trabajo": ("indice_estado_del_trabajo.md", "Estado del trabajo",
                           "proyecto, con fecha: qué espera cada frente. Mide antes de actuar."),
    "entorno": ("indice_entorno.md", "Entorno y herramientas", "máquina, hooks, accesos, disco."),
    "sin-clasificar": ("indice_sin_clasificar.md", "Sin clasificar",
                       "notas sin `metadata.indice`: ponles sección."),
}
# Encabezados `## …` de MEMORY.md y su sección, para absorber líneas puestas a mano en la raíz.
TITULO_A_SECCION = {v[1]: k for k, v in SECCIONES.items()}

CABECERA_RAIZ = """# Memoria de Frank — Yala

> **Índice generado** por `scripts/indice_memoria.py` desde las notas (desde el 2026-12-04). Cada nota dice
> su sección en `metadata.indice` (`{secciones}`); la línea sale de `metadata.titulo` (o `name`) y
> `description`. Una línea añadida a mano aquí o en un subíndice no se pierde: al regenerar pasa a la nota.
> Claude Code lee solo los primeros ~25 KB: aquí solo va «Cómo trabaja Jürgen» y un puntero por tema.

## Subíndices — ábrelos cuando el tema toque
"""

CABECERA_SUB = """---
name: {nombre}
description: {titulo}
metadata:
  type: reference
---

# {titulo}

Subíndice de `MEMORY.md`, generado por `scripts/indice_memoria.py` desde `metadata.indice: {slug}` de cada nota.

"""

ENLACE_LINEA = re.compile(r"^\s*-\s*\[([^\]]*)\]\(([^)\s]+\.md)\)")


# ------------------------------------------------------------------------------- frontmatter
def partir_frontmatter(texto):
    """(líneas del frontmatter, resto) o (None, texto) si no tiene."""
    if not texto.startswith("---\n"):
        return None, texto
    fin = texto.find("\n---", 4)
    if fin < 0:
        return None, texto
    cierre = texto.find("\n", fin + 4)
    resto = texto[cierre + 1:] if cierre >= 0 else ""
    return texto[4:fin].split("\n"), resto


def _valor(v):
    v = v.strip()
    if len(v) >= 2 and v[0] == v[-1] == '"':
        try:
            return json.loads(v)
        except ValueError:
            return v[1:-1]
    if len(v) >= 2 and v[0] == v[-1] == "'":
        return v[1:-1].replace("''", "'")
    return v


def leer_nota(texto):
    """{name, description, indice, titulo} de una nota; claves ausentes = None."""
    fm, _ = partir_frontmatter(texto)
    datos = {"name": None, "description": None, "indice": None, "titulo": None}
    if fm is None:
        return datos
    i = 0
    while i < len(fm):
        l = fm[i]
        m = re.match(r"^(name|description):\s*(.*)$", l)
        if m:
            clave, v = m.group(1), m.group(2)
            if v.strip() in ("|", ">", "|-", ">-", ""):
                partes = []
                while i + 1 < len(fm) and (fm[i + 1].startswith(" ") or not fm[i + 1].strip()):
                    i += 1
                    partes.append(fm[i].strip())
                datos[clave] = " ".join(p for p in partes if p)
            else:
                datos[clave] = _valor(v)
        m = re.match(r"^\s+(indice|titulo):\s*(.*)$", l)
        if m:
            datos[m.group(1)] = _valor(m.group(2))
        i += 1
    return datos


def poner_en_nota(texto, indice, titulo):
    """Añade `indice` (y `titulo`) bajo `metadata:` sin tocar nada más. Devuelve el texto nuevo."""
    fm, resto = partir_frontmatter(texto)
    if fm is None:
        return texto
    nuevas = [f"  indice: {indice}"]
    if titulo:
        nuevas.append(f"  titulo: {json.dumps(titulo, ensure_ascii=False)}")
    # Sustituye, no duplica: una nota con un `indice:` inválido (o el `titulo` que se reescribe) no queda
    # con la clave dos veces en el YAML.
    fm = [l for l in fm if not re.match(r"^\s+indice:", l) and not (titulo and re.match(r"^\s+titulo:", l))]
    if any(re.match(r"^metadata:\s*$", l) for l in fm):
        j = next(k for k, l in enumerate(fm) if re.match(r"^metadata:\s*$", l))
        k = j + 1
        while k < len(fm) and fm[k].startswith(" "):
            k += 1
        fm = fm[:k] + nuevas + fm[k:]
    else:
        fm = fm + ["metadata:"] + nuevas
    return "---\n" + "\n".join(fm) + "\n---\n" + resto


# ----------------------------------------------------------------------------------- lectores
class Disco:
    def __init__(self, carpeta):
        self.carpeta = carpeta

    def nombres(self):
        return sorted(os.listdir(self.carpeta)) if os.path.isdir(self.carpeta) else []

    def leer(self, nombre):
        ruta = os.path.join(self.carpeta, nombre)
        if not os.path.isfile(ruta):
            return None
        with open(ruta, encoding="utf-8") as fh:
            return fh.read()


class DeRef:
    def __init__(self, repo, ref, rel_carpeta):
        self.repo, self.ref, self.rel = repo, ref, rel_carpeta
        # -z: sin él, git entrecomilla los nombres no ASCII y la vista de la ref no cuadraría con la del disco.
        r = subprocess.run(["git", "-C", repo, "ls-tree", "-z", "--name-only", f"{ref}:{rel_carpeta}"],
                           capture_output=True, text=True)
        self._nombres = sorted(n for n in r.stdout.split("\0") if n) if r.returncode == 0 else []
        self._cache = {}
        if self._nombres:
            out = subprocess.run(["git", "-C", repo, "cat-file", "--batch"], capture_output=True,
                                 input="".join(f"{ref}:{rel_carpeta}/{n}\n" for n in self._nombres).encode()).stdout
            i = 0
            for n in self._nombres:
                fin = out.index(b"\n", i)
                cab = out[i:fin].split()
                if len(cab) < 3 or cab[-1] == b"missing":
                    self._cache[n], i = None, fin + 1
                    continue
                tam = int(cab[2])
                self._cache[n] = out[fin + 1:fin + 1 + tam].decode("utf-8")
                i = fin + 1 + tam + 1

    def nombres(self):
        return self._nombres

    def leer(self, nombre):
        return self._cache.get(nombre)


def es_nota(nombre):
    return nombre.endswith(".md") and nombre != INDICE and not nombre.startswith("indice_")


def archivos_de_indice(lector):
    return [n for n in lector.nombres() if n == INDICE or (n.startswith("indice_") and n.endswith(".md"))]


# --------------------------------------------------------------------------------- absorción
def colocaciones_a_mano(lector):
    """{nota: (sección, título)} de las líneas `- [título](nota.md)` que hay hoy en los índices.

    Manda el subíndice sobre la raíz (la raíz llegó a repetir 301 notas que ya tenían subíndice); entre
    subíndices, el primero por nombre de archivo.
    """
    por_archivo = {v[0]: k for k, v in SECCIONES.items() if k != "raiz"}
    res = {}
    orden = sorted(n for n in archivos_de_indice(lector) if n != INDICE) + [INDICE]
    for archivo in orden:
        texto = lector.leer(archivo) or ""
        seccion = por_archivo.get(archivo, "sin-clasificar" if archivo != INDICE else "raiz")
        for linea in texto.split("\n"):
            if archivo == INDICE and linea.startswith("## "):
                seccion = TITULO_A_SECCION.get(linea[3:].strip(), "raiz")
                continue
            m = ENLACE_LINEA.match(linea)
            if not m:
                continue
            titulo, destino = m.group(1).strip(), os.path.basename(m.group(2))
            if not es_nota(destino) or destino in res:
                continue
            if archivo == INDICE and seccion not in SECCIONES:
                seccion = "raiz"
            res[destino] = (seccion, titulo)
    return res


# --------------------------------------------------------------------------------- generación
def recortar(texto, n=MAX_DESC):
    texto = re.sub(r"\s+", " ", (texto or "").strip())
    return texto if len(texto) <= n else texto[:n - 1].rstrip() + "…"


def linea_de(nombre, datos):
    titulo = (datos.get("titulo") or datos.get("name") or nombre[:-3]).replace("]", ")").replace("[", "(")
    desc = recortar(datos.get("description"))
    return f"- [{titulo}]({nombre})" + (f" — {desc}" if desc else "")


def generar(lector, colocar=None):
    """{archivo: texto} del índice entero. `colocar` = colocaciones a mano para notas sin `indice`."""
    colocar = colocar or {}
    por_seccion = {k: [] for k in SECCIONES}
    for nombre in lector.nombres():
        if not es_nota(nombre):
            continue
        datos = leer_nota(lector.leer(nombre) or "")
        seccion = datos.get("indice")
        if seccion not in SECCIONES:
            seccion, titulo = colocar.get(nombre, ("sin-clasificar", None))
            if titulo and not datos.get("titulo"):
                datos["titulo"] = titulo
        por_seccion[seccion].append(linea_de(nombre, datos))

    salida = {}
    nombres_sec = " · ".join(k for k in SECCIONES if k != "sin-clasificar")
    raiz = [CABECERA_RAIZ.format(secciones=nombres_sec).rstrip("\n")]
    for slug, (archivo, titulo, gancho) in SECCIONES.items():
        if slug == "raiz" or (slug == "sin-clasificar" and not por_seccion[slug]):
            continue
        raiz.append(f"- [{titulo}]({archivo}) — {gancho}")
        cuerpo = CABECERA_SUB.format(nombre="indice-" + slug, titulo=titulo, slug=slug)
        salida[archivo] = cuerpo + "\n".join(por_seccion[slug]) + ("\n" if por_seccion[slug] else "")
    raiz += ["", f"## {SECCIONES['raiz'][1]}"] + por_seccion["raiz"]
    salida[INDICE] = "\n".join(raiz) + "\n"
    return salida


def huella(salida):
    h = hashlib.sha256()
    for archivo in sorted(salida):
        h.update(archivo.encode() + b"\0" + salida[archivo].encode() + b"\0")
    return h.hexdigest()[:12]


def huella_en_disco(lector):
    """Huella de los archivos de índice tal como están (lo que lee una sesión)."""
    return huella({n: lector.leer(n) or "" for n in archivos_de_indice(lector)})


def huerfanas(lector, salida):
    """Viñetas de los índices de hoy que la regeneración borraría sin dejar rastro.

    Una línea `- [t](nota.md)` a una nota que existe se absorbe (su sección pasa a la nota) y una que apunta
    a otro índice es un puntero que se regenera. Una que enlaza a una nota que ya no existe se va (borrar la
    nota es eso), pero con aviso: devuelve (bloquean, avisos). Bloquea la viñeta sin enlace válido —texto
    suelto, `#ancla`—, que desaparecería sin rastro: se lista y `--apply` no escribe nada.
    """
    existentes = set(lector.nombres())
    generadas = {l for texto in salida.values() for l in texto.split("\n")}
    bloquean, avisos = [], []
    for archivo in archivos_de_indice(lector):
        for linea in (lector.leer(archivo) or "").split("\n"):
            if not re.match(r"^\s*[-*]\s", linea) or linea in generadas:
                continue
            m = ENLACE_LINEA.match(linea)
            destino = os.path.basename(m.group(2)) if m else None
            if destino is None:
                bloquean.append((archivo, linea.strip()))
            elif destino not in existentes:
                avisos.append((archivo, linea.strip()))
    return bloquean, avisos


# --------------------------------------------------------------------------------------- CLI
def absorber(carpeta):
    """Escribe en cada nota sin `indice` la sección de su línea a mano. Devuelve cuántas tocó."""
    lector = Disco(carpeta)
    colocar = colocaciones_a_mano(lector)
    tocadas = 0
    for nombre in lector.nombres():
        if not es_nota(nombre):
            continue
        texto = lector.leer(nombre) or ""
        datos = leer_nota(texto)
        if datos.get("indice") in SECCIONES:
            continue
        seccion, titulo = colocar.get(nombre, ("sin-clasificar", None))
        nuevo = poner_en_nota(texto, seccion, titulo if not datos.get("titulo") else None)
        if nuevo != texto:
            with open(os.path.join(carpeta, nombre), "w", encoding="utf-8") as fh:
                fh.write(nuevo)
            tocadas += 1
    return tocadas


def main(argv=None):
    ap = argparse.ArgumentParser(description="Genera el índice de memoria de un agente desde sus notas.")
    ap.add_argument("--repo", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--agente", default="frank")
    modo = ap.add_mutually_exclusive_group()
    modo.add_argument("--apply", action="store_true")
    modo.add_argument("--huella", action="store_true")
    ap.add_argument("--ref")
    a = ap.parse_args(argv)
    rel = f".claude/agent-memory/{a.agente}"
    carpeta = os.path.join(a.repo, rel)
    if a.ref and not a.huella:
        ap.error("--ref solo vale con --huella")

    if a.huella:
        lector = DeRef(a.repo, a.ref, rel) if a.ref else Disco(carpeta)
        print(huella(generar(lector)))
        return 0
    if not os.path.isdir(carpeta):
        return 0
    if a.apply:
        perdidas, sin_nota = huerfanas(Disco(carpeta), generar(Disco(carpeta), colocaciones_a_mano(Disco(carpeta))))
        for archivo, linea in sin_nota:
            print(f"indice_memoria: quito una línea cuya nota no existe ({archivo}): {linea}")
        if perdidas:
            print(f"indice_memoria: {len(perdidas)} línea(s) de los índices no tienen nota y se perderían al regenerar. "
                  "Crea su nota (con metadata.indice) o bórralas, y vuelve a correr --apply:")
            for archivo, linea in perdidas:
                print(f"  {archivo}: {linea}")
            return 1
        tocadas = absorber(carpeta)
        salida = generar(Disco(carpeta))
        escritos = []
        for archivo, texto in salida.items():
            ruta = os.path.join(carpeta, archivo)
            if Disco(carpeta).leer(archivo) != texto:
                with open(ruta + ".tmp", "w", encoding="utf-8") as fh:
                    fh.write(texto)
                os.replace(ruta + ".tmp", ruta)
                escritos.append(archivo)
        for sobra in sorted(set(archivos_de_indice(Disco(carpeta))) - set(salida)):
            os.remove(os.path.join(carpeta, sobra))
            escritos.append(sobra + " (borrado)")
        if tocadas or escritos:
            print(f"indice_memoria: {tocadas} nota(s) con sección nueva; reescrito: {', '.join(escritos) or 'nada'}")
        tam = len(salida[INDICE].encode())
        if tam > TOPE_RAIZ:
            print(f"indice_memoria: AVISO {INDICE} pesa {tam // 1024} KB (> 24): Claude Code no lo leerá entero")
        return 0
    lector = Disco(carpeta)
    salida = generar(lector, colocaciones_a_mano(lector))
    malos = [n for n in sorted(set(salida) | set(archivos_de_indice(lector))) if lector.leer(n) != salida.get(n)]
    sin_seccion = [n for n in lector.nombres() if es_nota(n) and leer_nota(lector.leer(n) or "").get("indice") not in SECCIONES]
    if malos or sin_seccion:
        print(f"indice_memoria: el índice de {a.agente} no es el generado ({', '.join(malos) or 'notas sin sección'}"
              f"{f'; {len(sin_seccion)} nota(s) sin metadata.indice' if sin_seccion else ''}). "
              f"Regenera con: python3 scripts/indice_memoria.py --apply")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
