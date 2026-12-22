---
name: project-auditoria-widgets-espera-recorte
description: Auditoría de widgets del 22-dic-2026 (YAL-680) — propuesta de 15 a 8 esperando que Jürgen elija; retirar un widget del bundle congela los ya puestos, se ocultan con disfavoredLocations
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Auditoría de widgets: espera recorte"
---

Propuesta en `docs/auditorias/2026-12-21-widgets-widgetkit/README.md`; espera cinco decisiones de Jürgen (recorte, bloqueo,
tarjeta de presupuesto, ojo de ocultar montos, medir los puestos).

**Why:** Jürgen (21-dic): «tenemos demasiados y ni sabemos si todos son útiles». La telemetría cuenta toques, no cuál widget.

**How to apply:** no borrar widgets del bundle ni usar `supportedFamilies([])`: medido en iOS 27.2 (simulador), los ya puestos
se congelan con la última cifra y tras reiniciar quedan en blanco. `disfavoredLocations` los saca de la galería y siguen
vivos. Falta probarlo en bloqueo y en iPhone físico.
