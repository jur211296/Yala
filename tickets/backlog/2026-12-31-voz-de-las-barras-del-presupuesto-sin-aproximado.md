---
id: 2026-12-31-voz-de-las-barras-del-presupuesto-sin-aproximado
status: backlog
priority: low
area: "app, budgets"
created: 2026-12-31
updated: 2026-12-31
source: Revisor con checklist de YAL-889.
toca:
  - Yala/App/ViewModels/BudgetsViewModel.swift
  - Yala/App/Views/Planning/BudgetChartsView.swift
---
# VoiceOver no dice «aproximado» en las barras de un presupuesto con tasa dudosa

**Qué le pasa a la persona.** En Planificación › Presupuestos › un presupuesto › Gráficas, si parte de lo gastado salió de una
tasa aproximada, los registros de abajo llevan «≈» y VoiceOver lo dice; la barra de ese mes lee la cifra como exacta.

**Dónde.** `HistoryBar` no guarda cuánto de lo gastado es aproximado, así que `historyBarButtons` no puede pasar `isEstimate`
a `currencyHablada`. Viene de antes de YAL-889.

**Prueba de cierre.** Con un gasto en otra divisa y tasa caducada, la barra de ese mes se lee con «aproximado».
