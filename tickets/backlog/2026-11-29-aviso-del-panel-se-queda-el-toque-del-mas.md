---
id: 2026-11-29-aviso-del-panel-se-queda-el-toque-del-mas
status: backlog
priority: medium
area: "qa, avisos"
created: 2026-11-29
updated: 2026-11-29
source: "gate de «Robustez de avisos y correo» (29-nov-2026, Mini, iPhone 17 Pro, iOS 27.2)"
---

# `UndoNoticePlacementUITests/test_panel_noticeSitsAtTheBottom` cae en local, también con la base

Dueño: Frank. Revisar antes del 2026-12-13.

## Medido (29-nov-2026)

- Con el lote de robustez: 2 de 2 rojas en «Tocar la parte del «+» que se ve no abrió su menú: el aviso se quedó el
  toque» (línea 102), con el simulador recién borrado y a solas (centinela 0).
- Con `DraftDiscardUndoNotice.swift` devuelto a `origin/2.3` (`dcc7f035f9`): roja en «Control: el aviso salió» (línea 92,
  338 s), el mismo fallo que la nocturna de `2.3` del 29-nov (tanda 14, pasó al reintento).
- El lote solo cambia quién cierra el aviso (turno); la zona de toque (`NoticePassthroughWindow.hitTest`, `hitArea`) y el
  aviso del Panel, que no lleva botones, no cambian. Las otras dos pruebas de la clase pasan.

## Qué falta

Ver la corrida en vídeo (`xcresult` → mp4): si el toque del «+» cae sobre el aviso o si la pantalla de éxito y la hoja
«Hacer recurrente» dejan algo encima. Hasta entonces, la prueba no da veredicto en local.
