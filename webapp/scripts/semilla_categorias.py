#!/usr/bin/env python3
"""Genera `webapp/src/worker/semillaCategorias.ts` desde la semilla de iOS (paridad 9/9, el alta desde la web).

La semilla de categorías es la de `Yala/Seed/CategorySeed.swift` (`defaultCategorySeedDefinitions`): mismos colores,
íconos, necesidades y orden. Los nombres salen de las claves de `L10n.swift` y de los `Localizable.strings` de cada
idioma, igual que los pone el iPhone al sembrar. Si iOS cambia su semilla, se vuelve a correr:

    python3 webapp/scripts/semilla_categorias.py            # escribe el .ts
    python3 webapp/scripts/semilla_categorias.py --comprobar  # sale con 1 si el .ts no está al día
"""
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SALIDA = REPO / "webapp/src/worker/semillaCategorias.ts"
IDIOMAS = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT", "zh-Hans"]


def clave(l10n: str, enum: str, prop: str) -> str:
    seg = l10n[re.search(r"enum " + enum + r" \{", l10n).end():]
    return re.search(r"static var " + prop + r": String \{\s*ls\(\"([^\"]+)\"", seg).group(1)


def textos(idioma: str) -> dict:
    ruta = REPO / f"Yala/Resources/{idioma}.lproj/Localizable.strings"
    out = {}
    for m in re.finditer(r'^"((?:[^"\\]|\\.)+)"\s*=\s*"((?:[^"\\]|\\.)*)";', ruta.read_text(encoding="utf-8"), re.M):
        out[m.group(1)] = m.group(2).replace('\\"', '"')
    return out


def generar() -> str:
    src = (REPO / "Yala/Seed/CategorySeed.swift").read_text(encoding="utf-8")
    cuerpo = src[src.index("private func defaultCategorySeedDefinitions()"):src.index("/// Ejecuta la semilla de categorías")]
    l10n = (REPO / "Yala/Utils/L10n.swift").read_text(encoding="utf-8")
    cats = []
    patron = (r"CategorySeedDefinition\(\s*name: L10n\.Category\.(\w+),\s*colorHex: \"(#[0-9A-Fa-f]{6})\",\s*"
              r"isIncome: (true|false),\s*iconName: \"([^\"]+)\",\s*subcategories: \[(.*?)\]\s*\)")
    for cm in re.finditer(patron, cuerpo, re.S):
        subs = [{"clave": clave(l10n, "Subcategory", s.group(1)), "necesidad": s.group(2), "icono": s.group(3)}
                for s in re.finditer(r"name: L10n\.Subcategory\.(\w+), natureRawValue: \"(\w+)\",\s*iconName: \"([^\"]+)\"", cm.group(5))]
        cats.append({"clave": clave(l10n, "Category", cm.group(1)), "color": cm.group(2).upper(),
                     "ingreso": cm.group(3) == "true", "icono": cm.group(4), "subcategorias": subs})
    total = len(re.findall(r"name: L10n\.Subcategory\.", cuerpo))
    if not cats or sum(len(c["subcategorias"]) for c in cats) != total or len(cats) != len(re.findall(r"name: L10n\.Category\.", cuerpo)):
        sys.exit("semilla_categorias: no pude leer toda la semilla de CategorySeed.swift (cambió su forma)")
    claves = [c["clave"] for c in cats] + [s["clave"] for c in cats for s in c["subcategorias"]] + ["account.initialBalanceNote"]
    nombres = {}
    for idioma in IDIOMAS:
        t = textos(idioma)
        falta = [k for k in claves if k not in t]
        if falta:
            sys.exit(f"semilla_categorias: a {idioma} le faltan {falta}")
        nombres[idioma] = {k: t[k] for k in claves}
    j = lambda v: json.dumps(v, ensure_ascii=False)
    lineas = [
        "// GENERADO por webapp/scripts/semilla_categorias.py desde Yala/Seed/CategorySeed.swift y los Localizable.strings de",
        "// iOS. No se edita a mano: si cambia la semilla del iPhone, se vuelve a generar (el test lo comprueba).",
        "",
        "export interface SubcategoriaSemilla { clave: string; necesidad: string; icono: string }",
        "export interface CategoriaSemilla { clave: string; color: string; ingreso: boolean; icono: string; subcategorias: SubcategoriaSemilla[] }",
        "",
        "/** Las categorías de siempre, en el orden de la app (su `sort_order`). */",
        "export const SEMILLA: CategoriaSemilla[] = [",
    ]
    for c in cats:
        lineas.append(f"  {{ clave: {j(c['clave'])}, color: {j(c['color'])}, ingreso: {j(c['ingreso'])}, icono: {j(c['icono'])}, subcategorias: [")
        for s in c["subcategorias"]:
            lineas.append(f"    {{ clave: {j(s['clave'])}, necesidad: {j(s['necesidad'])}, icono: {j(s['icono'])} }},")
        lineas.append("  ] },")
    lineas += ["];", "", "/** Los nombres por idioma, como los pone el iPhone al sembrar. */",
               "export const NOMBRES_SEMILLA: Record<string, Record<string, string>> = {"]
    for idioma in IDIOMAS:
        lineas.append(f"  {j(idioma)}: {{")
        for k, v in nombres[idioma].items():
            lineas.append(f"    {j(k)}: {j(v)},")
        lineas.append("  },")
    lineas += ["};", ""]
    return "\n".join(lineas)


if __name__ == "__main__":
    nuevo = generar()
    if "--comprobar" in sys.argv:
        sys.exit(0 if SALIDA.exists() and SALIDA.read_text(encoding="utf-8") == nuevo else 1)
    SALIDA.write_text(nuevo, encoding="utf-8")
    print(f"semilla_categorias: {SALIDA.relative_to(REPO)} escrito")
