---
name: incorporar-lote-marca-todo-el-proyecto
description: decisiones.py incorporar-lote marca como incorporadas TODAS las pendientes del proyecto, también las que llegaron después de lanzar la sesión y son de otro trabajo; usar `incorporar` con el id propio
metadata:
  type: reference
  titulo: incorporar-lote marca todo
  indice: entorno
---

`decisiones.py incorporar-lote --proyecto Yala` no distingue: el 2026-12-28 marcó tres y solo una era del encargo; las otras
dos eran del rediseño de la web, capturadas mientras la sesión trabajaba. El registro es de solo añadir y no se desmarca.

**Why:** una decisión marcada deja de aparecer en el prompt de la sesión siguiente y se pierde sin aviso.

**How to apply:** antes, `decisiones.py pendientes --proyecto Yala`; si hay alguna que no es del encargo, `decisiones.py
incorporar` solo con el id propio, aunque el encargo pida `incorporar-lote`. Si ya pasó, deja el texto literal en un ticket.
