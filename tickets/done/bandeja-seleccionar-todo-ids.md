---
id: bandeja-seleccionar-todo-ids
status: done
priority: medium
area: "inbox"
created: 2026-12-18
updated: 2026-12-18
card: YAL-608
source: "mismo fallo que Registros (YAL-607), arreglado allí en el PR de revisión IA del 18-dic"
---

# Bandeja: «Seleccionar todo» compara cuántos hay elegidos, no cuáles

En el modo selección de la Bandeja, el botón «Seleccionar todo / Deseleccionar todo» (texto de la barra, icono del
círculo y etiqueta de accesibilidad) decidía con `selectedDraftIDs.count == filteredDrafts.count`. La selección
sobrevive al cambio de filtro (Pendientes, «Tu IA», Archivados; solo Avisos la vacía) y a un borrador que sale de la
lista (aprobado, archivado o borrado por sync), así que con tantos elegidos fuera de la vista como borradores visibles
el botón decía «Deseleccionar todo» sin nada visible marcado.

## Hecho cuando

El botón refleja solo los borradores del filtro visible, con pruebas unitarias del caso de mismo conteo.

## Resolución (2026-12-18)

- `InboxSelectAllLogic.allVisibleSelected(visible:selected:)` (en `InboxViewModel.swift`): función pura, `true` solo si
  hay visibles y todos están elegidos; los elegidos que no se ven no cuentan.
- `InboxView` la usa por una sola propiedad, `allVisibleDraftsSelected`, en los cuatro sitios que comparaban conteos.
- La acción no cambia (decisión mínima): «Seleccionar todo» deja elegidos exactamente los visibles y descarta los que no
  se ven; «Deseleccionar todo» vacía la selección. Las acciones en lote ya actuaban solo sobre los visibles elegidos.
- Pruebas: `YalaTests/BandejaSeleccionarTodo/BandejaSeleccionarTodoTests` (mismo conteo con otros borradores, mismo
  conteo con coincidencia parcial, más elegidos que visibles con todos los visibles elegidos, lista vacía, falta uno,
  y source-scan de que `InboxView` ya no decide por conteo).
- Queda igual, fuera del encargo: el contador «N seleccionados» cuenta también los elegidos que no se ven.
