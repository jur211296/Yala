---
id: statistics-trend-chart-does-not-mark-approximate-days
status: backlog
area: statistics
priority: low
created: 2026-12-27
updated: 2026-12-27
source: revisor con checklist del encargo 2026-12-27-lote-cifras-aproximadas-y-permisos (YAL-787)
---

# Estadísticas › Tendencias: la gráfica de saldo no marca con «≈» los días aproximados

## Qué pasa

Desde YAL-787, en el Panel el globo de la gráfica de saldo, su promedio y las etiquetas de la semana llevan «≈» cuando la
tasa de ese día es aproximada. En Estadísticas › Tendencias, el mismo día sale sin marca.

## Por qué

`TrendsTabView` monta la misma `TrendChartView` sin `approximateMagnitudes`. El procesador ya las da
(`TrendProcessingResult.balanceApproximateMagnitudes`); faltan guardarlas en su ViewModel y pasarlas. Mirar también
`balanceStartEndRow` y la cifra al recorrer.

## Cómo se cierra

El mismo día con la misma tasa dudosa lleva «≈» en el Panel y en Estadísticas, y con tasa exacta en ninguno.
