#!/usr/bin/env python3
"""Genera lo que Yala IA de la web reconoce sin red, desde las reglas del iPhone (YAL-861).

  python3 webapp/scripts/patrones_yala_ia.py

- `src/client/app/yala-ia/patrones.ts`: los patrones de `Yala/Services/Chat/Guiados/ChatGuided*Detector.swift` y los de la ruta sin
  modelo de `ChatIntentClassifierService.swift`, con su nombre de allí.
- `src/client/app/yala-ia/palabras.ts`: las palabras del día a día de cada categoría sembrada (`subcategory.words.*`) y sus nombres en
  los 16 idiomas, de `Localizable.strings`.

No se editan a mano: se cambia el Swift y se vuelve a correr.
"""
import json
import re
import unicodedata
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CHAT = RAIZ / "Yala/Services/Chat"
SALIDA = RAIZ / "webapp/src/client/app/yala-ia"
AVISO = "// GENERADO por webapp/scripts/patrones_yala_ia.py desde las reglas del iPhone. No se edita a mano.\n"

FICHEROS = [CHAT / "Guiados/ChatGuidedIntentDetector.swift", CHAT / "Guiados/ChatGuidedCreateDetector.swift", CHAT / "Guiados/ChatGuidedGroupDetector.swift", CHAT / "ChatIntentClassifierService.swift"]
CADENA = re.compile(r'#"(.*?)"#|"((?:[^"\\]|\\.)*)"')


def sin_comentarios(s: str) -> str:
    return "\n".join(l for l in s.split("\n") if not l.strip().startswith("//"))


def texto(m: re.Match) -> str:
    return m.group(1) if m.group(1) is not None else m.group(2).replace("\\\\", "\\").replace('\\"', '"')


def expresion(e: str, nombres: dict) -> str:
    """Cadenas, nombres y sumas: `#"a"# + verbos + #"b"#`."""
    out, i = "", 0
    while i < len(e):
        if e[i] in " \n+":
            i += 1
            continue
        m = CADENA.match(e, i)
        if m:
            out, i = out + texto(m), m.end()
            continue
        m = re.compile(r"\w+").match(e, i)
        if not m:
            raise SystemExit(f"no sé leer: {e[i:i+60]}")
        out, i = out + nombres[m.group(0)], m.end()
    return out


def partir(cuerpo: str) -> list:
    """Las piezas separadas por comas fuera de cadenas y paréntesis."""
    piezas, actual, nivel, i = [], "", 0, 0
    while i < len(cuerpo):
        m = CADENA.match(cuerpo, i)
        if m:
            actual, i = actual + m.group(0), m.end()
            continue
        c = cuerpo[i]
        nivel += (c == "(") - (c == ")")
        if c == "," and nivel == 0:
            piezas.append(actual)
            actual = ""
        else:
            actual += c
        i += 1
    piezas.append(actual)
    return [p.strip() for p in piezas if p.strip()]


def pieza(p: str, nombres: dict) -> str:
    if p.startswith("request("):
        v, f, n = (expresion(x, nombres) for x in partir(p[len("request("):-1]))
        return rf"\b(?:{v})\s+(?:(?:{f})\s+){{0,2}}(?:{n})\b"
    return expresion(p, nombres)


def cuerpo_de_lista(s: str, i: int) -> str:
    j = i
    while s[j] != "]" :
        m = CADENA.match(s, j)
        j = m.end() if m else j + 1
    return s[i:j]


def patrones() -> str:
    nombres, listas, conjuntos = {}, {}, {}
    for f in FICHEROS:
        s = sin_comentarios(f.read_text())
        for m in re.finditer(r'private static let (\w+) = (#?".*"#?)$', s, re.M):
            nombres[m.group(1)] = expresion(m.group(2), nombres)
        for m in re.finditer(r"private static let (\w+)(: \[String\]|: Set<String>)? = \[", s):
            piezas = [pieza(p, nombres) for p in partir(cuerpo_de_lista(s, m.end()))]
            (conjuntos if m.group(2) == ": Set<String>" else listas)[m.group(1)] = piezas
    out = AVISO
    out += "\nconst re = (...p: string[]): RegExp[] => p.map((x) => new RegExp(x, \"i\"));\n"
    for k, v in listas.items():
        out += f"\nexport const {k} = re(\n" + "".join(f"  {json.dumps(x, ensure_ascii=False)},\n" for x in v) + ");\n"
    out += f"\nexport const subcategoryNounPattern = re({json.dumps(nombres['subcategoryNounPattern'], ensure_ascii=False)});\n"
    for k, v in conjuntos.items():
        out += f"\nexport const {k}: ReadonlySet<string> = new Set({json.dumps(list(dict.fromkeys(v)), ensure_ascii=False)});\n"
    return out


def plegar(s: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if not unicodedata.combining(c)).replace("ł", "l").strip()


def palabras() -> str:
    swift = (RAIZ / "Yala/App/Logic/CategoryQuickPickLogic.swift").read_text()
    semillas = re.findall(r'"(\w+)"', cuerpo_de_lista(swift, swift.index("static let seeds: [String] = [") + len("static let seeds: [String] = [")))
    nombres, dichas = {s: [] for s in semillas}, {}
    for carpeta in sorted((RAIZ / "Yala/Resources").glob("*.lproj")):
        t = (carpeta / "Localizable.strings").read_text()
        pares = dict(re.findall(r'^"(subcategory\.[\w.]+)"\s*=\s*"((?:[^"\\]|\\.)*)";', t, re.M))
        idioma = carpeta.stem
        dichas[idioma] = {}
        for s in semillas:
            n = plegar(pares.get(f"subcategory.{s}", ""))
            if n and n not in nombres[s]:
                nombres[s].append(n)
            w = [plegar(x) for x in pares.get(f"subcategory.words.{s}", "").split(",")]
            dichas[idioma][s] = [x for x in dict.fromkeys(w) if len(x) >= 2]
    j = lambda x: json.dumps(x, ensure_ascii=False, separators=(",", ":"))
    out = AVISO + "\n/** Los nombres de cada categoría sembrada en los 16 idiomas, plegados. */\n"
    out += "export const NOMBRES: Readonly<Record<string, readonly string[]>> = {\n" + "".join(f"  {k}: {j(v)},\n" for k, v in nombres.items()) + "};\n"
    out += "\n/** Con qué palabras se nombra cada una en cada idioma, plegadas. */\nexport const PALABRAS: Readonly<Record<string, Readonly<Record<string, readonly string[]>>>> = {\n"
    for idioma, d in dichas.items():
        out += f"  {j(idioma)}: {{\n" + "".join(f"    {k}: {j(v)},\n" for k, v in d.items() if v) + "  },\n"
    return out + "};\n"


SALIDA.mkdir(parents=True, exist_ok=True)
(SALIDA / "patrones.ts").write_text(patrones())
(SALIDA / "palabras.ts").write_text(palabras())
print("ok")
