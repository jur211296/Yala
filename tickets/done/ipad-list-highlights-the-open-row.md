---
id: ipad-list-highlights-the-open-row
status: done
priority: low
area: "ipad, records, planning, adaptativo"
updated: 2026-12-15
created: 2026-09-29
source: "fase 1 del carril adaptativo (ipad-sidebar-and-list-detail-for-records-and-planning), 2026-09-29"
---

# En iPad, la lista no marca qué registro o presupuesto está abierto al lado

## Qué pasa

Desde la fase 1, en una ventana ancha Registros y Planificación enseñan la lista y el detalle a la vez. Pero la fila
abierta no se distingue de las demás: si bajas por la lista, no sabes cuál es la que ves a la derecha. Las apps de
Apple (Mail, Notas) la dejan resaltada.

## Qué hacer

- Registros: `RecordsViewModel.openRecordID` ya dice cuál es. `RecordRowView` tiene `isSelected`, pero es la marca del
  modo selección (casilla), así que hace falta un estado propio, sutil, con los tokens del DS.
- Planificación: el presupuesto abierto lo lleva la pila de la columna de detalle (`navigationDestination`), no un
  estado; habría que subirlo a un estado para poder marcar la fila.
- Solo en ancho regular: en iPhone no hay columna y la fila no cambia.

## Hecho cuando

- Capturas en `YalaLane-Adapt-iPad-Pro-13` con un registro y un presupuesto abiertos.
- `YalaLane-Adapt-iPhone-SE` y `-ProMax`: sin diferencias.

## Relacionados

- [[ipad-sidebar-and-list-detail-for-records-and-planning]] — la fase que abrió el detalle al lado.

## Medido en 2.1 (triage 2026-10-08)

- `openRecordID` solo se lee en `RecordsStandaloneView` y `DetailContainerView` para montar o cerrar el detalle; ninguna vista de fila lo consulta. Ningún commit posterior al 2026-09-29 añade un resaltado de la fila abierta.

Triage 2026-10-08: abierto · low → low · Ninguna fila de Registros mira `RecordsViewModel.openRecordID` (solo lo usan `RecordsStandaloneView` y `DetailContainerView` para el detalle); Planificación sigue sin estado del presupuesto abierto.

## Cierre (2026-12-15, lote L27 · iPad)

En ancho regular, la fila del registro o del presupuesto abierto al lado lleva el contorno de acento de 2 pt (el de `SelectableCardModifier`) y el rasgo `.isSelected` para VoiceOver. En iPhone no cambia nada. Fuera: Pagos, Metas, Cuotas, Grupos y Estadísticas › Registros no marcan aún su fila. Pruebas: `LoteL27ShownDetailTests` y `LoteL27iPadUITests.test_openRecord_marksItsRowInTheList` / `test_openBudget_marksItsRowInTheList`.
