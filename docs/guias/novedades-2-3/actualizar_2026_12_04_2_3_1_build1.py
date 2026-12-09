"""Actualización del 4-dic-2026: de la guía de la 2.3 (16) a la de la 2.3.1 (1).

Aplica `delta_2026_12_04_2_3_1_build1.json` sobre `inventario.json` y lo reescribe. No se aplica dos veces: si ya hay un ítem
del delta, para.

- Pone `nuevo_guia` a false y `cambio_guia` a "" en todo lo anterior.
- Suma los ítems nuevos: los PR que cambian la app mergeados en 2.3.1 entre el corte de la 2.3 (16) (merge de #1278) y el de la
  2.3.1 (1) (merge de la limpieza técnica dos, #1319). `build` es "2.3.1-1", para no confundirla con la 2.3 (1). Los de `FUERA` (PR que no entraron antes de archivar) quedan con `build` "no" y estado `todavia_no`.
- Aplica los cambios sobre ítems existentes (con su `cambio_guia`).

Fuentes: el cuerpo de cada PR (`gh pr view`), clasificado el 4-dic.
"""
import json
import os

FUERA = set()  # PR del delta que no entraron en la 2.3.1 (1); se rellena al archivar

AQUI = os.path.dirname(os.path.abspath(__file__))
RUTA = os.path.join(AQUI, "inventario.json")
items = json.load(open(RUTA))
delta = json.load(open(os.path.join(AQUI, "delta_2026_12_04_2_3_1_build1.json")))
ids_nuevos = {x["id"] for x in delta["nuevos"]}
if any(x["id"] in ids_nuevos for x in items):
    raise SystemExit("Ya aplicada: inventario.json tiene ítems de la 2.3.1 (1).")

by = {x["id"]: x for x in items}
for x in items:
    x["nuevo_guia"] = False
    x["cambio_guia"] = ""

for c in delta["cambios"]:
    x = by[c["id"]]
    x.update(c["campos"])
    x["nuevo_guia"] = True
    x["cambio_guia"] = c["cambio_guia"]

for x in delta["nuevos"]:
    x = dict(x)
    x["nuevo_guia"] = True
    if x["pr"] in FUERA:
        x["build"] = "no"
        x["estado"] = "todavia_no"
        x["activar"] = "No entró en la 2.3.1 (1): su PR seguía abierto al archivar. Llega en la próxima build."
        x["cambio_guia"] = "Nuevo en la guía: aún no en TestFlight."
    else:
        x["cambio_guia"] = "Nuevo en la guía: llegó en la 2.3.1 (1)."
    items.append(x)

json.dump(items, open(RUTA, "w"), ensure_ascii=False, indent=1)
print(len(items), "ítems;", sum(x["nuevo_guia"] for x in items), "nuevos o cambiados en la guía")
