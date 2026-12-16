---
name: grabacion-abierta-al-reinstalar-queda-corrupta
description: Una grabación de record_sim_video que sigue abierta mientras se reinstala la app queda sin índice (moov atom not found) y no se recupera; páralas antes de reinstalar
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Grabación abierta al reinstalar: corrupta"
---

Si una grabación de `record_sim_video` (XcodeBuildMCP) sigue abierta mientras se reinstala y relanza la app con
`simctl install`, el fichero que sale al pararla pesa lo normal (20 MB) pero `ffprobe` dice «moov atom not found»: no
se reproduce. Medido el 2026-12-16 (lote L30); el «antes» de la hoja de etiquetas se perdió así y quedó solo la cifra.

**Why:** la sesión de grabación se cortó por debajo al reinstalar, y el contenedor MP4 se queda sin su índice final.

**How to apply:** para un vídeo de «antes», para la grabación (`stop: true`) y compruébala con `ffprobe` antes de
reinstalar el build nuevo. Si hace falta el antes y el después, son dos grabaciones, cada una cerrada en su build.
