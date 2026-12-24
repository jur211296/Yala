---
name: no-se-ensena-en-el-iphone-no-es-en-ningun-sitio
description: Antes de guardar un dato interno en un campo que «no se enseña», busca quién lo lee en webapp/ y mcp/, no solo en la app
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "«No se enseña» en el iPhone no es en ningún sitio"
---

Un campo del borrador o del registro que la app no pinta puede salir tal cual en Yala web o en el conector de IA.

**Why:** 2026-12-24, YAL-742. Guardé las cuotas de un borrador en `InboxDraft.evidence` para no estrenar columna, tras buscar sus
lectores solo en `Yala/`. La web lo pinta en «Lo que llegó» y el conector lo devuelve en `detalle`: con la nube activa la persona
habría visto «cuotas:12:0.349:2026-10-10». Lo cazó el revisor, no una prueba.

**How to apply:** al reutilizar un campo que viaja, `grep` del nombre en snake_case (`raw_text`, `evidence`, `meta_ref`) en `webapp/src`
y `mcp/src`. Si alguno lo enseña, el arreglo va en el mismo PR y el cierre pide desplegarlo antes que la build.
