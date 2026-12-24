#!/usr/bin/env python3
"""Genera ../index.html: mete en pagina.html los SF Symbols que usa (los vectorizados de las maquetas de la Bandeja)."""
import json, pathlib, re
AQUI = pathlib.Path(__file__).parent
todos = json.loads((AQUI.parent.parent / '2026-12-22-maquetas-bandeja-y-esperas/fuente/iconos.json').read_text())
pagina = (AQUI / 'pagina.html').read_text()
usados = sorted(k for k in todos if re.search(rf"'{k}'", pagina))
iconos = json.dumps({k: todos[k] for k in usados}, separators=(',', ':'))
(AQUI.parent / 'index.html').write_text(pagina.replace('/*ICONOS*/{}', iconos))
print(usados)
