---
id: vidrio-en-controles-de-grupos-informes-y-planificacion
status: backlog
area: ui
priority: low
created: 2026-12-05
updated: 2026-12-05
source: docs/rendimiento-2-3-1/04-desplazar-medicion.md
---

# Quedan botones de vidrio dentro del contenido en Grupos, Informes y Planificación

## Qué pasa

La opción B de Jürgen (5-dic-2026, tirones 2.3.1 · 4) sacó el vidrio de los controles que viven dentro del contenido
que se desplaza, con la pieza común `contentControlFill`: la superficie blanca de las tarjetas con sombra suave. Se
aplicó a las piezas compartidas (el «?», la píldora de período, los chips, las cabeceras de sección, «Hoy»). Siguen de
vidrio, sin medir, los controles propios de:

- Grupos y Compartido: `GroupBalancesView`, `GroupsContainerView`, `GroupMembersView`, `GroupsEmptyStepsCard`.
- Informes: `GroupingChipsBar`, `ReportComparisonViews`, `CashFlowMonthCapsule`, `CashFlowMonthDetailView`.
- Formularios de Planificación: `BudgetEditorView`, `ScheduledPaymentEditorView`, `ScheduledPaymentDetailView`.
- Avisos del Panel: `CloudSignInNoticeBanner`, `CloudAdoptOfferBanner`, `OrphanedRecordsBanner`.

Al lado de la píldora o el «?» ya sólidos, conviven dos estilos en esas pantallas.

## Qué hacer

1. Medir con la plantilla SwiftUI en el iPhone 14 cuánto pesa cada uno al desplazar (receta en el informe).
2. Pasar a `contentControlFill` los que estén dentro de un scroll; los que flotan (barras, el «+») se quedan de vidrio.
3. Capturas antes y después en claro y oscuro para Jürgen.
